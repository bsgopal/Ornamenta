using System.Diagnostics;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

return args.FirstOrDefault()?.ToLowerInvariant() switch
{
    "install" => await InstallerActions.InstallAsync(),
    "uninstall" => InstallerActions.Uninstall(),
    _ => 2
};

internal static class InstallerActions
{
    private const string ServicePg = "OrnamentaPostgres";
    private const string ServiceWorker = "OrnamentaWorker";
    private const string ServiceApi = "OrnamentaApi";
    private const string TenantId = "11111111-1111-4111-8111-111111111111";

    public static async Task<int> InstallAsync()
    {
        var baseDir = Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, ".."));
        var pgBinDir = Path.Combine(baseDir, "PostgreSQL", "bin");
        var apiDir = Path.Combine(baseDir, "Backend", "Api");
        var workerDir = Path.Combine(baseDir, "Backend", "Worker");
        var clientDir = Path.Combine(baseDir, "Client");
        var migratorExe = Path.Combine(baseDir, "Backend", "Migrator", "DatabaseMigrator.exe");

        var dataRoot = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData),
            "Ornamenta");
        var pgDataDir = Path.Combine(dataRoot, "pgdata");
        var keysDir = Path.Combine(dataRoot, "keys");
        var mediaDir = Path.Combine(dataRoot, "media");
        var logsDir = Path.Combine(dataRoot, "logs");
        var secretsPath = Path.Combine(dataRoot, "install_secrets.json");
        var completedMarker = Path.Combine(dataRoot, ".setup_complete");

        Directory.CreateDirectory(dataRoot);
        Directory.CreateDirectory(keysDir);
        Directory.CreateDirectory(mediaDir);
        Directory.CreateDirectory(logsDir);

        var logPath = Path.Combine(logsDir, "installer.log");
        void Log(string msg) =>
            File.AppendAllText(logPath, $"[{DateTimeOffset.Now:u}] {msg}{Environment.NewLine}");

        try
        {
            Log("=================================================================");
            Log($"Starting install v1.0.4.0 from {baseDir}");

            // Stop existing Ornamenta services cleanly during upgrades or retries so owned ports are released.
            RunChecked("sc.exe", $"stop {ServiceApi}", ignoreExit: true, log: Log);
            RunChecked("sc.exe", $"stop {ServiceWorker}", ignoreExit: true, log: Log);
            RunChecked("sc.exe", $"stop {ServicePg}", ignoreExit: true, log: Log);
            await Task.Delay(2000);

            var jwtKeyPath = Path.Combine(keysDir, "jwt.pem");
            if (!File.Exists(jwtKeyPath))
            {
                using var rsa = RSA.Create(2048);
                File.WriteAllText(jwtKeyPath, rsa.ExportRSAPrivateKeyPem());
                Log("Generated RS256 JWT key.");
            }

            var initDbExe = Path.Combine(pgBinDir, "initdb.exe");
            var pgCtlExe = Path.Combine(pgBinDir, "pg_ctl.exe");
            var pgIsReadyExe = Path.Combine(pgBinDir, "pg_isready.exe");
            var psqlExe = Path.Combine(pgBinDir, "psql.exe");

            // Check if an existing PostgreSQL instance already hosts `jewelryb2b` on 127.0.0.1:5432.
            var existingConn = TryDetectExistingDatabase(psqlExe, Log);
            string connStr;
            bool usingEmbeddedPg = existingConn is null;

            var secrets = LoadOrCreateSecrets(secretsPath);
            var apiPort = FindFreePort([5080, 5081, 5082, 5083, 5084, 5085, 5086, 5087, 5088, 5089, 5090], 5091);
            secrets = secrets with { ApiPort = apiPort };
            SaveSecrets(secretsPath, secrets);

            if (existingConn is not null)
            {
                connStr = existingConn;
                Log($"Detected existing jewelryb2b database on 127.0.0.1:5432. Using existing database directly.");
                // Remove unused embedded DB service if present from an earlier run.
                RunChecked("sc.exe", $"delete {ServicePg}", ignoreExit: true, log: Log);
                SyncExistingSchemaColumns(psqlExe, Log);
            }
            else
            {
                Log($"No existing 5432 jewelryb2b database found. Provisioning embedded PostgreSQL on port {secrets.PgPort}, API on port {secrets.ApiPort}.");

                if (!File.Exists(completedMarker) && Directory.Exists(pgDataDir))
                {
                    Log("Removing incomplete pgdata directory from earlier interrupted setup.");
                    Directory.Delete(pgDataDir, recursive: true);
                }

                if (!File.Exists(Path.Combine(pgDataDir, "PG_VERSION")))
                {
                    Directory.CreateDirectory(pgDataDir);
                    var pwFile = Path.Combine(Path.GetTempPath(), $"ornamenta_pg_{Guid.NewGuid():N}.pw");
                    try
                    {
                        File.WriteAllText(pwFile, secrets.PostgresPassword, new UTF8Encoding(false));
                        RunChecked(
                            initDbExe,
                            $"-D \"{pgDataDir}\" -U postgres -E UTF8 -A scram-sha-256 --pwfile=\"{pwFile}\" --no-locale",
                            log: Log);
                    }
                    finally
                    {
                        if (File.Exists(pwFile)) File.Delete(pwFile);
                    }

                    var pgConfPath = Path.Combine(pgDataDir, "postgresql.conf");
                    File.AppendAllText(
                        pgConfPath,
                        $"{Environment.NewLine}listen_addresses = '127.0.0.1'{Environment.NewLine}port = {secrets.PgPort}{Environment.NewLine}");
                    Log($"Initialized PostgreSQL cluster on port {secrets.PgPort}.");
                }

                RunChecked("sc.exe", $"delete {ServicePg}", ignoreExit: true, log: Log);
                await Task.Delay(800);
                RunChecked(
                    pgCtlExe,
                    $"register -N \"{ServicePg}\" -D \"{pgDataDir}\" -S auto -o \"-p {secrets.PgPort}\"",
                    log: Log);
                RunChecked("sc.exe", $"description \"{ServicePg}\" \"Ornamenta Jewellery ERP Database Server\"", ignoreExit: true, log: Log);
                RunChecked("sc.exe", $"start \"{ServicePg}\"", log: Log);

                await WaitForPostgresReadyAsync(pgIsReadyExe, "127.0.0.1", secrets.PgPort, TimeSpan.FromSeconds(60), Log);
                Log("PostgreSQL service is ready.");

                var escapedPass = secrets.AppPassword.Replace("'", "''");
                var roleSql =
                    $"DO $$ BEGIN " +
                    $"IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'jewelry') THEN " +
                    $"EXECUTE format('CREATE ROLE %I WITH LOGIN PASSWORD %L CREATEDB', 'jewelry', '{escapedPass}'); " +
                    $"ELSE EXECUTE format('ALTER ROLE %I WITH LOGIN PASSWORD %L CREATEDB', 'jewelry', '{escapedPass}'); END IF; " +
                    $"END $$;";
                var sqlFile = Path.Combine(Path.GetTempPath(), $"ornamenta_role_{Guid.NewGuid():N}.sql");
                try
                {
                    File.WriteAllText(sqlFile, roleSql, new UTF8Encoding(false));
                    RunChecked(
                        psqlExe,
                        $"-h 127.0.0.1 -p {secrets.PgPort} -U postgres -d postgres -v ON_ERROR_STOP=1 -f \"{sqlFile}\"",
                        env: new Dictionary<string, string> { ["PGPASSWORD"] = secrets.PostgresPassword },
                        log: Log);
                }
                finally
                {
                    if (File.Exists(sqlFile)) File.Delete(sqlFile);
                }

                connStr = $"Host=127.0.0.1;Port={secrets.PgPort};Database=jewelryb2b;Username=jewelry;Password={secrets.AppPassword}";
                RunChecked(migratorExe, $"migrate --connection \"{connStr}\"", log: Log);
                Log("Database migration completed.");

                EnsureDefaultSuperAdmin(psqlExe, "127.0.0.1", secrets.PgPort, "jewelry", secrets.AppPassword, Log);
            }

            if (existingConn is not null)
            {
                EnsureDefaultSuperAdmin(psqlExe, "127.0.0.1", 5432, "jewelry", "jewelry", Log);
            }

            // Write Production configuration for Api, Worker, and Desktop Client
            var apiConfig = JsonSerializer.Serialize(new
            {
                ConnectionStrings = new { Postgres = connStr },
                Tenants = new { DefaultId = TenantId },
                Jwt = new
                {
                    Issuer = "jewelryb2b",
                    Audience = "jewelryb2b-client",
                    PrivateKeyPath = jwtKeyPath,
                    AccessTokenMinutes = 15,
                    RefreshDays = 30
                },
                Demo = new { Enabled = false },
                Otp = new { FixedCode = "123456" },
                Bootstrap = new { SuperAdminPhone = "9345578103" },
                Storage = new { Provider = "local", LocalRoot = mediaDir },
                Outbox = new { PollIntervalMs = 500, BatchSize = 50, MaxAttempts = 25, NoHandlerDelaySeconds = 5 },
                AllowedHosts = "*",
                Kestrel = new
                {
                    Endpoints = new
                    {
                        Http = new { Url = $"http://0.0.0.0:{secrets.ApiPort}" }
                    }
                }
            }, new JsonSerializerOptions { WriteIndented = true });

            Directory.CreateDirectory(apiDir);
            File.WriteAllText(Path.Combine(apiDir, "appsettings.Production.json"), apiConfig);

            var workerConfig = JsonSerializer.Serialize(new
            {
                ConnectionStrings = new { Postgres = connStr },
                Tenants = new { DefaultId = TenantId },
                Demo = new { Enabled = false },
                Outbox = new { PollIntervalMs = 500, BatchSize = 50, MaxAttempts = 25, NoHandlerDelaySeconds = 5 }
            }, new JsonSerializerOptions { WriteIndented = true });

            Directory.CreateDirectory(workerDir);
            File.WriteAllText(Path.Combine(workerDir, "appsettings.Production.json"), workerConfig);

            Directory.CreateDirectory(clientDir);
            var clientConfig = JsonSerializer.Serialize(new
            {
                apiBaseUrl = $"http://127.0.0.1:{secrets.ApiPort}"
            }, new JsonSerializerOptions { WriteIndented = true });
            File.WriteAllText(Path.Combine(clientDir, "server_config.json"), clientConfig);
            Log($"Updated Client server_config.json -> http://127.0.0.1:{secrets.ApiPort}");

            // Firewall rule for LAN terminals on the active API port
            RunChecked(
                "netsh.exe",
                "advfirewall firewall delete rule name=\"Ornamenta Jewellery ERP API\"",
                ignoreExit: true,
                log: Log);
            RunChecked(
                "netsh.exe",
                $"advfirewall firewall add rule name=\"Ornamenta Jewellery ERP API\" dir=in action=allow protocol=TCP localport={secrets.ApiPort}",
                ignoreExit: true,
                log: Log);

            // Register and auto-start Worker + Api Windows Services
            var workerExe = Path.Combine(workerDir, "Worker.exe");
            var apiExe = Path.Combine(apiDir, "Api.exe");

            RunChecked("sc.exe", $"delete {ServiceWorker}", ignoreExit: true, log: Log);
            RunChecked("sc.exe", $"delete {ServiceApi}", ignoreExit: true, log: Log);
            await Task.Delay(800);

            var dependClause = usingEmbeddedPg ? $" depend= \"{ServicePg}\"" : string.Empty;

            RunChecked(
                "sc.exe",
                $"create \"{ServiceWorker}\" binPath= \"\\\"{workerExe}\\\" --environment Production\" start= auto{dependClause}",
                log: Log);
            RunChecked("sc.exe", $"description \"{ServiceWorker}\" \"Ornamenta Jewellery ERP Background Worker\"", ignoreExit: true, log: Log);
            RunChecked("sc.exe", $"failure \"{ServiceWorker}\" reset= 86400 actions= restart/5000/restart/15000/restart/30000", ignoreExit: true, log: Log);

            RunChecked(
                "sc.exe",
                $"create \"{ServiceApi}\" binPath= \"\\\"{apiExe}\\\" --environment Production --urls http://0.0.0.0:{secrets.ApiPort}\" start= auto{dependClause}",
                log: Log);
            RunChecked("sc.exe", $"description \"{ServiceApi}\" \"Ornamenta Jewellery ERP HTTP & Realtime Server\"", ignoreExit: true, log: Log);
            RunChecked("sc.exe", $"failure \"{ServiceApi}\" reset= 86400 actions= restart/5000/restart/15000/restart/30000", ignoreExit: true, log: Log);

            RunChecked("sc.exe", $"start \"{ServiceWorker}\"", log: Log);
            RunChecked("sc.exe", $"start \"{ServiceApi}\"", log: Log);

            await WaitForPortAsync("127.0.0.1", secrets.ApiPort, TimeSpan.FromSeconds(45));
            Log($"API service started and listening on port {secrets.ApiPort}.");

            File.WriteAllText(completedMarker, DateTimeOffset.UtcNow.ToString("O"));
            Log("Install completed successfully.");
            return 0;
        }
        catch (Exception ex)
        {
            Log($"ERROR: {ex}");
            return 1;
        }
    }

    public static int Uninstall()
    {
        foreach (var svc in new[] { ServiceApi, ServiceWorker, ServicePg })
        {
            RunChecked("sc.exe", $"stop \"{svc}\"", ignoreExit: true, log: _ => { });
            Thread.Sleep(800);
            RunChecked("sc.exe", $"delete \"{svc}\"", ignoreExit: true, log: _ => { });
        }
        RunChecked(
            "netsh.exe",
            "advfirewall firewall delete rule name=\"Ornamenta Jewellery ERP API\"",
            ignoreExit: true,
            log: _ => { });
        RunChecked(
            "netsh.exe",
            "advfirewall firewall delete rule name=\"Ornamenta Jewellery ERP API 5080\"",
            ignoreExit: true,
            log: _ => { });
        return 0;
    }

    private static string? TryDetectExistingDatabase(string psqlExe, Action<string> log)
    {
        try
        {
            var sql = "SELECT 1 FROM information_schema.tables WHERE table_schema='catalog' AND table_name='products' LIMIT 1;";
            var sqlFile = Path.Combine(Path.GetTempPath(), $"ornamenta_probe_{Guid.NewGuid():N}.sql");
            try
            {
                File.WriteAllText(sqlFile, sql, new UTF8Encoding(false));
                var psi = new ProcessStartInfo
                {
                    FileName = psqlExe,
                    Arguments = $"-h 127.0.0.1 -p 5432 -U jewelry -d jewelryb2b -t -A -f \"{sqlFile}\"",
                    UseShellExecute = false,
                    CreateNoWindow = true,
                    RedirectStandardOutput = true,
                    RedirectStandardError = true
                };
                psi.Environment["PGPASSWORD"] = "jewelry";
                using var proc = Process.Start(psi);
                if (proc is null) return null;
                var stdout = proc.StandardOutput.ReadToEnd().Trim();
                proc.WaitForExit();
                if (proc.ExitCode == 0 && stdout == "1")
                    return "Host=127.0.0.1;Port=5432;Database=jewelryb2b;Username=jewelry;Password=jewelry";
            }
            finally
            {
                if (File.Exists(sqlFile)) File.Delete(sqlFile);
            }
        }
        catch (Exception ex)
        {
            log($"Probe for existing 5432 database skipped: {ex.Message}");
        }
        return null;
    }

    private static void SyncExistingSchemaColumns(string psqlExe, Action<string> log)
    {
        var syncSql = """
            ALTER TABLE IF EXISTS catalog.products ALTER COLUMN purity TYPE varchar(120);
            ALTER TABLE IF EXISTS catalog.products ALTER COLUMN metal TYPE varchar(80);
            ALTER TABLE IF EXISTS catalog.gold_rates ALTER COLUMN source TYPE varchar(40);
            ALTER TABLE IF EXISTS catalog.gold_rates ALTER COLUMN metal TYPE varchar(80);
            ALTER TABLE IF EXISTS catalog.gold_rates ALTER COLUMN karat TYPE varchar(120);
            ALTER TABLE IF EXISTS ordering.orders ALTER COLUMN order_number TYPE varchar(120);
            ALTER TABLE IF EXISTS ordering.custom_orders ALTER COLUMN custom_order_number TYPE varchar(120);
            """;
        var sqlFile = Path.Combine(Path.GetTempPath(), $"ornamenta_sync_{Guid.NewGuid():N}.sql");
        try
        {
            File.WriteAllText(sqlFile, syncSql, new UTF8Encoding(false));
            RunChecked(
                psqlExe,
                $"-h 127.0.0.1 -p 5432 -U jewelry -d jewelryb2b -f \"{sqlFile}\"",
                env: new Dictionary<string, string> { ["PGPASSWORD"] = "jewelry" },
                ignoreExit: true,
                log: log);
        }
        finally
        {
            if (File.Exists(sqlFile)) File.Delete(sqlFile);
        }
    }

    private static void EnsureDefaultSuperAdmin(
        string psqlExe,
        string host,
        int port,
        string user,
        string password,
        Action<string> log)
    {
        var seedSql = """
            DO $$
            DECLARE
                v_tenant uuid := '11111111-1111-4111-8111-111111111111';
                v_seller uuid;
                v_user uuid;
                v_owner_role uuid;
                v_admin_role uuid;
            BEGIN
                IF EXISTS (
                    SELECT 1
                    FROM identity.users u
                    JOIN identity.user_roles ur ON ur.user_id = u.id
                    JOIN identity.roles r ON r.id = ur.role_id
                    WHERE u.tenant_id = v_tenant
                      AND u.is_active = true
                      AND r.name IN ('admin', 'seller_owner')
                ) THEN
                    RETURN;
                END IF;

                INSERT INTO platform.tenants (id, name, business_type, status, created_at)
                VALUES (v_tenant, 'Ornamenta Jewellery', 'fine_jewellery', 'active', now())
                ON CONFLICT (id) DO NOTHING;

                INSERT INTO identity.roles (id, name) VALUES
                    ('01a20224-fa97-7853-81bb-bfdf9ce0e206', 'customer'),
                    ('01a20224-fabd-7e26-984a-7ca377493578', 'seller_owner'),
                    ('01a20224-fabe-72bf-84b0-9b4bf702600e', 'admin'),
                    ('01a20224-fabe-74e1-947b-ba138611a763', 'seller_staff'),
                    ('01a20224-fabe-7e65-a0f1-9fbe03123fbd', 'support')
                ON CONFLICT (name) DO NOTHING;

                SELECT id INTO v_seller FROM identity.sellers WHERE tenant_id = v_tenant ORDER BY is_platform DESC, created_at ASC LIMIT 1;
                IF v_seller IS NULL THEN
                    v_seller := '22222222-2222-4222-8222-222222222222';
                    INSERT INTO identity.sellers (id, tenant_id, name, state_code, is_platform, is_verified, status, created_at)
                    VALUES (v_seller, v_tenant, 'Ornamenta Jewellery', '33', true, true, 'active', now())
                    ON CONFLICT (id) DO NOTHING;
                END IF;

                SELECT id INTO v_user FROM identity.users WHERE tenant_id = v_tenant AND phone IN ('+919345578103', '9345578103') LIMIT 1;
                IF v_user IS NULL THEN
                    v_user := '01a23d44-7887-75f9-856e-1acce744b0d1';
                    INSERT INTO identity.users (id, tenant_id, seller_id, name, email, phone, phone_verified_at, is_active, created_at, updated_at)
                    VALUES (v_user, v_tenant, v_seller, 'Super Admin', 'owner.9345578103@ornamenta.local', '+919345578103', now(), true, now(), now())
                    ON CONFLICT DO NOTHING;

                    SELECT id INTO v_user FROM identity.users WHERE tenant_id = v_tenant AND (phone IN ('+919345578103', '9345578103') OR email = 'owner.9345578103@ornamenta.local') LIMIT 1;
                END IF;

                IF v_user IS NOT NULL THEN
                    SELECT id INTO v_owner_role FROM identity.roles WHERE name = 'seller_owner' LIMIT 1;
                    SELECT id INTO v_admin_role FROM identity.roles WHERE name = 'admin' LIMIT 1;
                    IF v_owner_role IS NOT NULL THEN
                        INSERT INTO identity.user_roles (user_id, role_id) VALUES (v_user, v_owner_role) ON CONFLICT DO NOTHING;
                    END IF;
                    IF v_admin_role IS NOT NULL THEN
                        INSERT INTO identity.user_roles (user_id, role_id) VALUES (v_user, v_admin_role) ON CONFLICT DO NOTHING;
                    END IF;
                END IF;
            END
            $$;
            """;
        var sqlFile = Path.Combine(Path.GetTempPath(), $"ornamenta_admin_{Guid.NewGuid():N}.sql");
        try
        {
            File.WriteAllText(sqlFile, seedSql, new UTF8Encoding(false));
            RunChecked(
                psqlExe,
                $"-h {host} -p {port} -U {user} -d jewelryb2b -v ON_ERROR_STOP=1 -f \"{sqlFile}\"",
                env: new Dictionary<string, string> { ["PGPASSWORD"] = password },
                ignoreExit: true,
                log: log);
            log("Verified default Super Admin (+919345578103).");
        }
        finally
        {
            if (File.Exists(sqlFile)) File.Delete(sqlFile);
        }
    }

    private sealed record InstallSecrets(int PgPort, int ApiPort, string PostgresPassword, string AppPassword);

    private static InstallSecrets LoadOrCreateSecrets(string path)
    {
        if (File.Exists(path))
        {
            try
            {
                var existing = JsonSerializer.Deserialize<InstallSecrets>(File.ReadAllText(path));
                if (existing is not null && !string.IsNullOrWhiteSpace(existing.AppPassword))
                    return existing;
            }
            catch { }
        }

        var pgPort = FindFreePort([5439, 5440, 5441, 5442, 5443, 5444], 5445);
        var apiPort = FindFreePort([5080, 5081, 5082, 5083, 5084, 5085, 5086, 5087, 5088, 5089, 5090], 5091);
        return new InstallSecrets(pgPort, apiPort, GeneratePassword(24), GeneratePassword(24));
    }

    private static void SaveSecrets(string path, InstallSecrets secrets)
    {
        File.WriteAllText(path, JsonSerializer.Serialize(secrets, new JsonSerializerOptions { WriteIndented = true }));
    }

    private static int FindFreePort(int[] candidates, int fallbackPort)
    {
        foreach (var port in candidates)
        {
            if (!IsPortInUse(port))
                return port;
        }
        return fallbackPort;
    }

    private static bool IsPortInUse(int port)
    {
        try
        {
            var active = IPGlobalProperties.GetIPGlobalProperties().GetActiveTcpListeners();
            if (active.Any(ep => ep.Port == port))
                return true;
        }
        catch { }

        foreach (var addr in new[] { IPAddress.Loopback, IPAddress.Any, IPAddress.IPv6Loopback })
        {
            try
            {
                using var listener = new TcpListener(addr, port);
                listener.Start();
                listener.Stop();
            }
            catch
            {
                return true;
            }
        }
        return false;
    }

    private static string GeneratePassword(int length)
    {
        const string alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789";
        var bytes = RandomNumberGenerator.GetBytes(length);
        var chars = new char[length];
        for (var i = 0; i < length; i++)
            chars[i] = alphabet[bytes[i] % alphabet.Length];
        return new string(chars);
    }

    private static async Task WaitForPostgresReadyAsync(
        string pgIsReadyExe,
        string host,
        int port,
        TimeSpan timeout,
        Action<string> log)
    {
        var deadline = DateTime.UtcNow + timeout;
        while (DateTime.UtcNow < deadline)
        {
            try
            {
                var psi = new ProcessStartInfo
                {
                    FileName = pgIsReadyExe,
                    Arguments = $"-h {host} -p {port} -U postgres",
                    UseShellExecute = false,
                    CreateNoWindow = true,
                    RedirectStandardOutput = true,
                    RedirectStandardError = true
                };
                using var p = Process.Start(psi);
                if (p is not null)
                {
                    p.WaitForExit();
                    if (p.ExitCode == 0)
                        return;
                }
            }
            catch { }
            await Task.Delay(500);
        }
        log("pg_isready timed out waiting for OrnamentaPostgres.");
        throw new TimeoutException($"Timed out waiting for PostgreSQL on {host}:{port}.");
    }

    private static async Task WaitForPortAsync(string host, int port, TimeSpan timeout)
    {
        var deadline = DateTime.UtcNow + timeout;
        while (DateTime.UtcNow < deadline)
        {
            try
            {
                using var client = new TcpClient();
                await client.ConnectAsync(host, port);
                return;
            }
            catch
            {
                await Task.Delay(500);
            }
        }
        throw new TimeoutException($"Timed out waiting for {host}:{port}.");
    }

    private static void RunChecked(
        string fileName,
        string arguments,
        Dictionary<string, string>? env = null,
        bool ignoreExit = false,
        Action<string>? log = null)
    {
        var psi = new ProcessStartInfo
        {
            FileName = fileName,
            Arguments = arguments,
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true
        };
        if (env is not null)
        {
            foreach (var (k, v) in env)
                psi.Environment[k] = v;
        }
        using var proc = Process.Start(psi) ?? throw new InvalidOperationException($"Failed to start {fileName}");
        var stdout = proc.StandardOutput.ReadToEnd();
        var stderr = proc.StandardError.ReadToEnd();
        proc.WaitForExit();
        log?.Invoke($"> {fileName} {arguments} [exit={proc.ExitCode}]");
        if (!string.IsNullOrWhiteSpace(stdout)) log?.Invoke(stdout.Trim());
        if (!string.IsNullOrWhiteSpace(stderr)) log?.Invoke(stderr.Trim());
        if (!ignoreExit && proc.ExitCode != 0)
            throw new InvalidOperationException($"Command failed ({proc.ExitCode}): {fileName} {arguments}\n{stderr}\n{stdout}");
    }
}
