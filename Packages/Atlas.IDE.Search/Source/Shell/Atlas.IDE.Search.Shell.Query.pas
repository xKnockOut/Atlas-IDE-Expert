/// <summary>Fenster „Atlas-Abfrage“ im Modul Suche: verbindet es mit Server und Projekteinstellungen.</summary>
/// <remarks>
/// Fenster „Atlas-Abfrage“ (#1351) im Modul Suche, Teil der Komposition: verbindet TAtlasIdeCodeQuery mit dem Server
/// (abbrechbare Anfragen über den Scope des Moduls, Symbolnamen für die Vervollständigung) und mit der atlas.json des
/// Projekts („Als Regel speichern …“). Antworten erreichen das Modul nur, solange es angemeldet ist (Regel
/// 3).</remarks>
unit Atlas.IDE.Search.Shell.Query;

interface

uses
  Atlas.IDE.Base.Foundation.Modules;

type
  TAtlasSearchQuery = class
  public
    /// <summary>Teil Query der Feature-Tabelle starten; Anfragen laufen über AScope.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Baut das Fenster ab und merkt sich, dass der Teil nicht mehr läuft.</summary>
    class procedure Stop; static;
    /// <summary>Läuft der Teil?</summary>
    class function Started: Boolean; static;
    /// <summary>Zeigt das Fenster „Atlas-Abfrage“.</summary>
    class procedure Show; static;
    /// <summary>query.enabled an?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Übernimmt geänderte Einstellungen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Gibt dem Fenster das aktuelle Thema.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Core.Host,
  Atlas.Plugin.Settings.JsonText,
  Atlas.IDE.Base.Core.Modules.BaseServices,
  Atlas.IDE.Search.Query.Contract,
  Atlas.IDE.Search.Query.Providers.Model,
  Atlas.IDE.Search.Query.Hosting.Parts,
  Atlas.IDE.Search.Query.Hosting.Service;

const
  /// <summary>Symbolnamen beim Tippen im Fenster „Atlas-Abfrage“: lieber keine Vorschläge als die IDE aufhalten.
  /// </summary>
  cQuerySymbolTimeoutMs = 1500;

var
  GStarted: Boolean;

/// <summary>Abbrechbare Anfrage an den laufenden Server (startet keinen) über AScope; die Antwort nur, solange das
/// Modul angemeldet ist. Eigene Routine, damit die anonyme Methode nur den Scope festhält.</summary>
function Requester(const AScope: IAtlasModuleScope): TAtlasCodeQueryRequest;
begin
  Result :=
    function(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>;
      const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasIdeHost.RunRequestAsync(AScope, TAtlasFeature.Query,
        TAtlasServerRequest.Create(AMethod, AParamsJson, ATimeoutMs, ACancelled), ADone);
    end;
end;

/// <summary>Symbole zu APrefix aus der Symbolsuche; leer ohne laufenden Server.</summary>
function SymbolsOf(const APrefix: string): TArray<TAtlasSymbol>;
var
  mSession: TLspSession;
begin
  mSession := TAtlasIdeHost.RunningSession;
  if mSession = nil then
  begin
    Exit(nil);
  end;
  try
    Result := mSession.WorkspaceSymbols(APrefix, cQuerySymbolTimeoutMs);
  except
    on ELspClientError do
      Result := nil;
  end;
end;

/// <summary>Symbolnamen für die Vervollständigung der Abfrage; welche hinter das Wort passen, entscheidet AModel.
/// </summary>
function QuerySymbols(const AModel: IAtlasQueryModel): TAtlasCodeQuerySymbols;
begin
  Result :=
    function(const APredicate, APrefix: string): TArray<string>
    begin
      Result := AModel.SymbolNames(APredicate, SymbolsOf(APrefix));
    end;
end;

/// <summary>Bisherige Liste queries der atlas.json des Projekts als JSON; '' ohne.</summary>
function ExistingQueriesJson: string;
var
  mProject: TJSONObject;
  mExisting: TJSONValue;
begin
  Result := '';
  mProject := TAtlasJsonText.Parse(TAtlasBaseServices.ProjectSettings.Text);
  try
    if mProject <> nil then
    begin
      mExisting := mProject.GetValue('queries');
      if mExisting is TJSONArray then
      begin
        Result := mExisting.ToJSON([]);
      end;
    end;
  finally
    mProject.Free;
  end;
end;

function QuerySettingsFile: string;
begin
  Result := TAtlasBaseServices.ProjectSettings.FileName;
end;

function WriteQueryValue(APath, AJson: string): Boolean;
begin
  Result := TAtlasBaseServices.ProjectSettings.WriteValue(APath, AJson);
end;

/// <summary>atlas.json des Projekts für „Als Regel speichern …“.</summary>
function QueryProjectFile: TAtlasQueryProjectFile;
begin
  Result.SettingsFile := QuerySettingsFile;
  Result.ExistingQueries := ExistingQueriesJson;
  Result.WriteValue := WriteQueryValue;
end;

{ TAtlasSearchQuery }

class procedure TAtlasSearchQuery.Start(const AScope: IAtlasModuleScope);
var
  mModel: IAtlasQueryModel;
begin
  mModel := TAtlasQueryModel.Create;
  TAtlasIdeCodeQuery.Install(Requester(AScope), QuerySymbols(mModel), mModel, QueryProjectFile);
  GStarted := True;
end;

class procedure TAtlasSearchQuery.Stop;
begin
  GStarted := False;
  TAtlasIdeCodeQuery.Uninstall;
end;

class function TAtlasSearchQuery.Started: Boolean;
begin
  Result := GStarted;
end;

class procedure TAtlasSearchQuery.Show;
begin
  TAtlasIdeCodeQuery.ShowWindow;
end;

class function TAtlasSearchQuery.Enabled: Boolean;
begin
  Result := TAtlasIdeCodeQuery.Enabled;
end;

class procedure TAtlasSearchQuery.ApplySettings;
begin
  TAtlasIdeCodeQuery.ApplySettings;
end;

class procedure TAtlasSearchQuery.ThemeChanged;
begin
  TAtlasIdeCodeQuery.ThemeChanged;
end;

end.
