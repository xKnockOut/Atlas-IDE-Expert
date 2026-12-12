unit Adapters.Lsp.ExeSize.Tests;

// Tests für den Host-Adapter, der atlas.server.exeSize die Größen aus Core gibt (#559): Antwort als JSON, Einstellungen
// je Projektdatei, Fehler von Core mit Grund.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Tests.SbomDiskProject;

type
  [TestFixture]
  TLspExeSizeAdapterTests = class
  private
    FProject: TSbomDiskProject;
    FAsked: string;
    function Asked: TProc<string>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AnswersWithJsonAndAsksSettings;
    [Test]
    procedure MissingProjectGivesReason;
  end;

implementation

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Sbom.Contract,
  Adapters.Lsp.ExeSize,
  Adapters.Sbom.Files,
  Core.Sbom,
  Lsp.Contract;

procedure TLspExeSizeAdapterTests.Setup;
begin
  FProject := TSbomDiskProject.Create;
  FAsked := '';
end;

procedure TLspExeSizeAdapterTests.TearDown;
begin
  FreeAndNil(FProject);
  FAsked := '';
end;

function TLspExeSizeAdapterTests.Asked: TProc<string>;
begin
  Result :=
    procedure(AProject: string)
    begin
      FAsked := AProject;
    end;
end;

/// <summary>Host mit den Dateien auf der Platte. Eigene Routine: Fängt eine zweite anonyme Methode derselben Routine
/// die Variable mit der ersten ein, hält sich ihr gemeinsamer Rahmen selbst fest (Leck).</summary>
function DiskHost: TCoreSbomHost;
begin
  Result := Default(TCoreSbomHost);
  Result.Files :=
    function: ISbomFiles
    begin
      Result := TSbomDiskFiles.New;
    end;
end;

function AdapterOf(const AOnAsked: TProc<string>): ILspExeSize;
var
  mHost: TCoreSbomHost;
begin
  mHost := DiskHost;
  Result := TLspExeSizeAdapter.New(
    function(const AProject: string): TServerSettings
    begin
      AOnAsked(AProject);
      Result := TServerSettings.Default;
    end,
    function: TCoreSbomHost
    begin
      Result := mHost;
    end);
end;

procedure TLspExeSizeAdapterTests.AnswersWithJsonAndAsksSettings;
var
  mRequest: TLspExeSizeRequest;
  mJson, mError: string;
begin
  mRequest := Default(TLspExeSizeRequest);
  mRequest.Project := FProject.ProjectFile;
  mRequest.Threshold := -1;
  Assert.IsTrue(AdapterOf(Asked()).Run(mRequest, mJson, mError), mError);
  Assert.Contains(mJson, '"entries"');
  Assert.Contains(mJson, '"state":"noMap"');
  Assert.AreEqual(FProject.ProjectFile, FAsked);
end;

procedure TLspExeSizeAdapterTests.MissingProjectGivesReason;
var
  mRequest: TLspExeSizeRequest;
  mJson, mError: string;
begin
  mRequest := Default(TLspExeSizeRequest);
  mRequest.Project := FProject.Path('Gibt' + PathDelim + 'Es.dproj');
  Assert.IsFalse(AdapterOf(Asked()).Run(mRequest, mJson, mError));
  Assert.AreNotEqual('', mError);
end;

end.
