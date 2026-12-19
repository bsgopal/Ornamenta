# Build stage
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

COPY . .
RUN dotnet restore src/Api/Api.csproj && dotnet restore tools/DatabaseMigrator/DatabaseMigrator.csproj
RUN dotnet publish src/Api/Api.csproj -c Release --no-restore -o /app/api
RUN dotnet publish tools/DatabaseMigrator/DatabaseMigrator.csproj -c Release --no-restore -o /app/migrator

# Runtime stage
FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS final
WORKDIR /app

COPY --from=build /app/api ./api
COPY --from=build /app/migrator ./migrator

ENV ASPNETCORE_ENVIRONMENT=Production
ENV PORT=10000
EXPOSE 10000

CMD ["sh", "-c", "dotnet /app/migrator/DatabaseMigrator.dll migrate && exec dotnet /app/api/Api.dll --urls http://0.0.0.0:${PORT:-10000}"]
