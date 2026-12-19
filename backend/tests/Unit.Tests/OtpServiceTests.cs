using BuildingBlocks.Caching;
using Identity.Auth;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.FileProviders;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging.Abstractions;

namespace Unit.Tests;

public sealed class OtpServiceTests
{
    [Fact]
    public async Task IssueAsync_uses_demo_code_in_development()
    {
        var tickets = new MemoryTicketStore();
        var sms = new RecordingSmsSender();
        var service = new OtpService(
            tickets,
            sms,
            NullLogger<OtpService>.Instance,
            new TestHostEnvironment(Environments.Development));

        var code = await service.IssueAsync("+15555550123", "127.0.0.1");

        Assert.Equal("123456", code);
        Assert.Equal("123456", sms.Code);
    }

    [Fact]
    public async Task IssueAsync_uses_configured_fixed_code_in_production()
    {
        var tickets = new MemoryTicketStore();
        var sms = new RecordingSmsSender();
        var config = new ConfigurationBuilder()
            .AddInMemoryCollection(new Dictionary<string, string?>
            {
                ["Otp:FixedCode"] = "123456"
            })
            .Build();
        var service = new OtpService(
            tickets,
            sms,
            NullLogger<OtpService>.Instance,
            new TestHostEnvironment(Environments.Production),
            config);

        var code = await service.IssueAsync("+15555550123", "127.0.0.1");

        Assert.Equal("123456", code);
        Assert.Equal("123456", sms.Code);
    }

    private sealed class RecordingSmsSender : ISmsSender
    {
        public string? Code { get; private set; }

        public Task SendAsync(string phone, string code, CancellationToken ct = default)
        {
            Code = code;
            return Task.CompletedTask;
        }
    }

    private sealed class MemoryTicketStore : ITicketStore
    {
        private readonly Dictionary<string, string> _values = [];

        public Task<string?> GetAsync(string key, CancellationToken ct = default) =>
            Task.FromResult(_values.TryGetValue(key, out var value) ? value : null);

        public Task SetAsync(
            string key,
            string value,
            TimeSpan ttl,
            CancellationToken ct = default)
        {
            _values[key] = value;
            return Task.CompletedTask;
        }

        public Task<bool> RemoveAsync(string key, CancellationToken ct = default) =>
            Task.FromResult(_values.Remove(key));
    }

    private sealed class TestHostEnvironment(string environmentName) : IHostEnvironment
    {
        public string EnvironmentName { get; set; } = environmentName;
        public string ApplicationName { get; set; } = nameof(OtpServiceTests);
        public string ContentRootPath { get; set; } = AppContext.BaseDirectory;
        public IFileProvider ContentRootFileProvider { get; set; } = new NullFileProvider();
    }
}
