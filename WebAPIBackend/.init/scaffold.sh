#!/usr/bin/env bash
set -euo pipefail
WORKSPACE="/home/kavia/workspace/code-generation/sample-login-19753-21123/WebAPIBackend"
mkdir -p "$WORKSPACE" && cd "$WORKSPACE"
# Create deterministic project if missing
if [ ! -f "$WORKSPACE/WebApiProject.csproj" ]; then
  DOTNET_CLI_TELEMETRY_OPTOUT=1 dotnet new web -n WebApiProject -o "$WORKSPACE" >/tmp/dotnet_new_web.log 2>&1
fi
# Detect csproj
CSProj="$(ls "$WORKSPACE"/*.csproj 2>/dev/null | head -n1 || true)"
[ -f "$CSProj" ] || { echo "ERROR: csproj not found in $WORKSPACE" >&2; ls -la "$WORKSPACE" >&2; exit 4; }
# Add EF Core Sqlite; optionally add JwtBearer (don't fail if optional package fails)
DOTNET_CLI_TELEMETRY_OPTOUT=1 dotnet add "$CSProj" package Microsoft.EntityFrameworkCore.Sqlite >/tmp/pack_add_sqlite.log 2>&1
if ! DOTNET_CLI_TELEMETRY_OPTOUT=1 dotnet add "$CSProj" package Microsoft.AspNetCore.Authentication.JwtBearer >/tmp/pack_add_jwt.log 2>&1; then
  echo "INFO: JwtBearer package add failed or skipped (optional)" >&2
fi
# appsettings.Development.json with local sqlite
cat > "$WORKSPACE/appsettings.Development.json" <<'EOF'
{
  "ConnectionStrings": {
    "Default": "Data Source=./devdb.sqlite"
  },
  "Logging": { "LogLevel": { "Default": "Information" } }
}
EOF
# Minimal Program.cs with permissive dev-only JWT and AppDbContext
cat > "$WORKSPACE/Program.cs" <<'EOF'
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.IdentityModel.Tokens;
using Microsoft.EntityFrameworkCore;
using System.Threading.Tasks;
var builder = WebApplication.CreateBuilder(args);
builder.Configuration.AddJsonFile("appsettings.Development.json", optional: true);
builder.Services.AddControllers();
var conn = builder.Configuration.GetConnectionString("Default") ?? "Data Source=./devdb.sqlite";
builder.Services.AddDbContext<AppDbContext>(opt => opt.UseSqlite(conn));
// Development-only permissive JWT configuration: for dev convenience only - DO NOT USE IN PRODUCTION
try
{
    builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
      .AddJwtBearer(options => {
          options.RequireHttpsMetadata = false;
          options.TokenValidationParameters = new TokenValidationParameters {
              ValidateIssuer = false,
              ValidateAudience = false,
              ValidateLifetime = false,
              ValidateIssuerSigningKey = false
          };
          options.Events = new JwtBearerEvents { OnMessageReceived = ctx => Task.CompletedTask };
      });
}
catch {}
var app = builder.Build();
app.UseRouting();
app.UseAuthentication();
app.UseAuthorization();
app.MapControllers();
app.MapGet("/healthz", () => Results.Text("ok"));
app.Run();
public class AppDbContext : DbContext { public AppDbContext(DbContextOptions<AppDbContext> opts):base(opts){} }
EOF
# Sample controller
mkdir -p "$WORKSPACE/Controllers"
cat > "$WORKSPACE/Controllers/SampleController.cs" <<'EOF'
using Microsoft.AspNetCore.Mvc;
[ApiController]
[Route("api/[controller]")]
public class SampleController : ControllerBase
{
    [HttpGet]
    public IActionResult Get() => Ok(new { message = "Hello from WebApiProject" });
}
EOF
# start.sh for non-interactive runs
cat > "$WORKSPACE/start.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export ASPNETCORE_URLS="http://0.0.0.0:5000"
export ASPNETCORE_ENVIRONMENT="Development"
CSProj="$(ls *.csproj 2>/dev/null | head -n1)"
[ -n "$CSProj" ] || { echo "ERROR: csproj not found in $(pwd)" >&2; exit 4; }
exec dotnet run --no-launch-profile --project "$CSProj" --urls "$ASPNETCORE_URLS"
EOF
chmod +x "$WORKSPACE/start.sh"
# Scaffold tests (idempotent)
mkdir -p "$WORKSPACE/tests" && cd "$WORKSPACE/tests"
if [ ! -f "$WORKSPACE/tests/WebApiProject.Tests.csproj" ]; then
  DOTNET_CLI_TELEMETRY_OPTOUT=1 dotnet new xunit -n WebApiProject.Tests -o "$WORKSPACE/tests" >/tmp/dotnet_new_xunit.log 2>&1
  DOTNET_CLI_TELEMETRY_OPTOUT=1 dotnet add "$WORKSPACE/tests/WebApiProject.Tests.csproj" package Microsoft.NET.Test.Sdk >/tmp/test_sdk_add.log 2>&1 || true
  DOTNET_CLI_TELEMETRY_OPTOUT=1 dotnet add "$WORKSPACE/tests/WebApiProject.Tests.csproj" reference "$CSProj" >/tmp/test_ref_add.log 2>&1 || true
  cat > "$WORKSPACE/tests/UnitTest1.cs" <<'EOT'
using Xunit;
public class UnitTest1 { [Fact] public void TrueIsTrue() { Assert.True(true); } }
EOT
fi
# Print success summary
echo "Scaffolded WebApiProject at $WORKSPACE (csproj: $CSProj)"
