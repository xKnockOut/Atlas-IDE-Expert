unit Core.DocBrowser.TestSupport;

// Prüfbank des Doku-Browsers: eine Unit im Index, die Projektdateien sind einstellbar.

interface

uses
  Core.DocBrowser.Source,
  Core.Workspace.Registry,
  Core.Workspace.Settings;

type
  /// <summary>Quelle des Doku-Browsers über die eine Unit cUnit.</summary>
  TDocBrowserBench = class
  public const
    cFile = 'C:\P\Farben.pas';
    cUnit = '/// <summary>Farben.</summary>'#10'unit Farben;'#10'interface'#10'type'#10 +
      '  /// <summary>Eine Farbe.</summary>'#10 +
      '  TFarbe = class'#10'  private'#10'    procedure Geheim;'#10'  public'#10'    procedure Mische;'#10'  end;'#10 +
      'implementation'#10'procedure TFarbe.Geheim;'#10'begin'#10'end;'#10 +
      'procedure TFarbe.Mische;'#10'begin'#10'end;'#10'end.'#10;
  private
    FRegistry: TCoreWorkspaceRegistry;
    FSettings: TCoreWorkspaceSettings;
  public
    Source: TCoreDocSource;
    /// <summary>Datei, die ProjectFiles meldet; '' = keine (Projekt gewechselt, noch nicht geladen).</summary>
    ProjectFile: string;
    constructor Create;
    destructor Destroy; override;
    /// <summary>Neuer Stand des Index mit derselben Unit.</summary>
    procedure Reindex;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Logging.Providers.Logger;

function ReadUnit(const AFileName: string; out AText: string): Boolean;
begin
  Result := SameText(AFileName, TDocBrowserBench.cFile);
  AText := '';
  if Result then
  begin
    AText := TDocBrowserBench.cUnit;
  end;
end;

function NoSelection(const AOrigin: string): string;
begin
  Result := '';
end;

function NoActive: string;
begin
  Result := '';
end;

function NoLanguageLevel(const AUri: string): string;
begin
  Result := '';
end;

{ TDocBrowserBench }

constructor TDocBrowserBench.Create;
var
  mRegistry: TCoreWorkspaceRegistryServices;
begin
  inherited Create;
  mRegistry := Default(TCoreWorkspaceRegistryServices);
  mRegistry.Logger := TLogger.Create;
  mRegistry.SelectedProject := NoSelection;
  mRegistry.ActiveProject := NoActive;
  mRegistry.ReadText := ReadUnit;
  FRegistry := TCoreWorkspaceRegistry.Create(mRegistry);
  FSettings := TCoreWorkspaceSettings.Create(FRegistry, NoLanguageLevel);
  ProjectFile := cFile;
  Source.Workspaces := FRegistry;
  Source.Settings := FSettings;
  Source.Index := TSymbolIndex.Create;
  Source.ReadText := ReadUnit;
  Source.ProjectFiles :=
    function: TArray<string>
    begin
      Result := nil;
      if ProjectFile <> '' then
      begin
        Result := [ProjectFile];
      end;
    end;
  Reindex;
end;

destructor TDocBrowserBench.Destroy;
begin
  Source := Default(TCoreDocSource);
  FreeAndNil(FSettings);
  FreeAndNil(FRegistry);
  inherited;
end;

procedure TDocBrowserBench.Reindex;
begin
  Source.Index.AddUnit(TIndexExtractor.ExtractText(cUnit, cFile, nil));
end;

end.
