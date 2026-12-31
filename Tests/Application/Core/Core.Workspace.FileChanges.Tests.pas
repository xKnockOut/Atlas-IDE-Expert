unit Core.Workspace.FileChanges.Tests;

// Dateiänderungen: Quelltexte gehen in die Projektprüfung, .inc prüft offene Dateien neu, Einstellungen lesen neu,
// Projektdateien ohne Arbeitsbereich und fremde Dateien bewirken nichts.

interface

uses
  DUnitX.TestFramework,
  Core.Workspace.FileChanges,
  Core.Workspace.Registry;

type
  [TestFixture]
  TCoreFileChangesTests = class
  private
    FRegistry: TCoreWorkspaceRegistry;
    FChanges: TCoreFileChanges;
    FEvents: string;
    function NewServices: TCoreFileChangesServices;
    /// <summary>Meldet die Änderung an AFileName; Ergebnis: was die Dienste gemeldet bekamen.</summary>
    function EventsOf(const AFileName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Geänderte Unit: nur die Projektprüfung.</summary>
    [Test]
    procedure SourceChangeChecksAffected;
    /// <summary>Geänderte .inc: zusätzlich die offenen Dateien neu prüfen (#860).</summary>
    [Test]
    procedure IncludeChangeRefreshesOpenFiles;
    /// <summary>Globale Einstellungen und atlas.json gehen an die Einstellungen.</summary>
    [Test]
    procedure SettingsFilesReload;
    /// <summary>Projektdatei ohne Ordner und fremde Dateien bewirken nichts.</summary>
    [Test]
    procedure UnknownFilesDoNothing;
    /// <summary>Ohne Ordner, der die Datei kennt, übernimmt die Tipp-Pause nichts.</summary>
    [Test]
    procedure TypedTextWithoutWorkspace;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Logging.Providers.Logger;

function NoText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

function NoSelection(const AOrigin: string): string;
begin
  Result := '';
end;

function NoActive: string;
begin
  Result := '';
end;

{ TCoreFileChangesTests }

function TCoreFileChangesTests.NewServices: TCoreFileChangesServices;
begin
  Result := Default(TCoreFileChangesServices);
  Result.Logger := TLogger.Create;
  Result.Workspaces := FRegistry;
  Result.IsGlobalSettingsFile :=
    function(const AFileName: string): Boolean
    begin
      Result := AFileName = 'settings.json';
    end;
  Result.LoadGlobalSettings :=
    procedure
    begin
      FEvents := FEvents + 'global;';
    end;
  Result.ConfigurationChanged :=
    procedure(const AFileName: string)
    begin
      FEvents := FEvents + 'configuration:' + AFileName + ';';
    end;
  Result.IsProjectFile :=
    function(const AFileName: string): Boolean
    begin
      Result := ExtractFileExt(AFileName) = '.dproj';
    end;
  Result.RefreshLater :=
    procedure
    begin
      FEvents := FEvents + 'refresh;';
    end;
  Result.Affected :=
    procedure(const AFiles: TArray<string>)
    begin
      FEvents := FEvents + 'affected:' + string.Join(',', AFiles) + ';';
    end;
end;

function TCoreFileChangesTests.EventsOf(const AFileName: string): string;
begin
  FEvents := '';
  FChanges.Handle(TArray<TFileChange>.Create(TFileChange.Create(AFileName, TFileChangeKind.Changed)));
  Result := FEvents;
end;

procedure TCoreFileChangesTests.Setup;
var
  mRegistry: TCoreWorkspaceRegistryServices;
begin
  mRegistry := Default(TCoreWorkspaceRegistryServices);
  mRegistry.Logger := TLogger.Create;
  mRegistry.SelectedProject := NoSelection;
  mRegistry.ActiveProject := NoActive;
  mRegistry.ReadText := NoText;
  FRegistry := TCoreWorkspaceRegistry.Create(mRegistry);
  FChanges := TCoreFileChanges.Create(NewServices);
end;

procedure TCoreFileChangesTests.TearDown;
begin
  FreeAndNil(FChanges);
  FreeAndNil(FRegistry);
  FEvents := '';
end;

procedure TCoreFileChangesTests.SourceChangeChecksAffected;
begin
  Assert.AreEqual('affected:A.pas;', EventsOf('A.pas'));
  Assert.AreEqual('affected:B.dpr;', EventsOf('B.dpr'));
end;

procedure TCoreFileChangesTests.IncludeChangeRefreshesOpenFiles;
begin
  Assert.AreEqual('refresh;affected:Defines.inc;', EventsOf('Defines.inc'));
end;

procedure TCoreFileChangesTests.SettingsFilesReload;
begin
  Assert.AreEqual('global;', EventsOf('settings.json'));
  Assert.AreEqual('configuration:atlas.json;', EventsOf('atlas.json'));
end;

procedure TCoreFileChangesTests.UnknownFilesDoNothing;
begin
  Assert.AreEqual('', EventsOf('P.dproj'));
  Assert.AreEqual('', EventsOf('Liesmich.txt'));
end;

procedure TCoreFileChangesTests.TypedTextWithoutWorkspace;
begin
  Assert.IsFalse(FChanges.ApplyTypedText('A.pas', 'unit A;'));
  Assert.AreEqual('', FEvents);
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreFileChangesTests);

end.
