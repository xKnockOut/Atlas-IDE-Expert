/// <summary>Überwachungsliste des Fensters „Variablen“ (#853): Ausdrücke je Projekt samt Bindung an Klasse oder Unit
/// (#2550).</summary>
/// <remarks>
/// Überwachungsliste des Fensters „Variablen“ (#853): cLimit Ausdrücke je
/// Projekt samt Bindung an Klasse oder Unit (#2550, TAtlasWatchStore) in
/// %LOCALAPPDATA%\Atlas\debug-variables-watches.json, gelesen beim ersten
/// Zugriff. Ist die Datei gesperrt, beginnt Atlas leer und überschreibt sie
/// nicht. Projekt wie im Fenster „Auswerten“: beim Debuggen das gestartete,
/// sonst das aktive (SwitchProject). Lesen und Ändern nennen ihr Projekt selbst:
/// Es ist das angezeigte, auch wenn inzwischen ein anderes aktiv ist (#4573).
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.VariablesStore;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Dialogs,
  Atlas.IDE.Debugger.Debug.Contract.Variables,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  TAtlasIdeVariablesStore = class
  private
    FDebug: TAtlasDebugContext;
  public const
    /// <summary>Gebundene Ausdrücke sammeln sich je Klasse an: doppelt so viele wie ohne Bindung (#2550).
    /// </summary>
    cLimit = 200;
    cFileName = 'debug-variables-watches.json';
  private
    FWatches: IAtlasWatchStore;
    FLoaded: Boolean;
    FFile: IAtlasDebugUserFile;
    FProject: string;
    /// <summary>Lädt die Ablage beim ersten Aufruf.</summary>
    procedure Load;
    /// <summary>Speichert die Ablage, außer die Datei ließ sich nicht lesen.</summary>
    procedure Save;
  public
    /// <summary>Legt die Ablage an.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    destructor Destroy; override;
    /// <summary>Ist das aktuelle Projekt ein anderes als beim letzten Aufruf? AProject: das aktuelle.</summary>
    function SwitchProject(out AProject: string): Boolean;
    /// <summary>Überwachte Ausdrücke von AProject in der Reihenfolge, in der sie dazukamen.</summary>
    function Items(const AProject: string): TAtlasScopedWatches;
    /// <summary>Neuer Ausdruck in AProject, gilt überall.</summary>
    procedure Add(const AProject, AExpression: string);
    /// <summary>Entfernt AExpression aus AProject und speichert.</summary>
    procedure Remove(const AProject, AExpression: string);
    /// <summary>Bindung eines Ausdrucks von AProject ändern (#2550).</summary>
    procedure SetScope(const AProject, AExpression: string; const AScope: TAtlasWatchScope);
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Hosting.VariablesTexts;

/// <summary>Was in der Datei steht, für die Meldung, wenn sie sich nicht schreiben lässt.</summary>
function What: string;
begin
  Result := TAtlasVariablesStrings.Text(TAtlasVariablesTextId.VariablesWatchesKind);
end;

{ TAtlasIdeVariablesStore }

constructor TAtlasIdeVariablesStore.Create(ADebug: TAtlasDebugContext);
begin
  FDebug := ADebug;
  inherited Create;
  FWatches := FDebug.ValueLogic.Variables.NewWatchStore(cLimit);
  FFile := FDebug.ValueLogic.Dialogs.NewUserFile(cFileName);
end;

destructor TAtlasIdeVariablesStore.Destroy;
begin
  FFile := nil;
  FWatches := nil;
  FProject := '';
  inherited Destroy;
end;

procedure TAtlasIdeVariablesStore.Load;
begin
  if FLoaded then
  begin
    Exit;
  end;
  FLoaded := True;
  FFile.Load(What,
    function(const AText: string): Boolean
    begin
      Result := FWatches.LoadFromText(AText);
    end);
end;

procedure TAtlasIdeVariablesStore.Save;
begin
  if FFile.Writable then
  begin
    FFile.Save(What, FWatches.ToText);
  end;
end;

function TAtlasIdeVariablesStore.SwitchProject(out AProject: string): Boolean;
begin
  Load;
  AProject := FDebug.CurrentProject.FileName;
  Result := not SameText(AProject, FProject) or (FProject = '');
  FProject := AProject;
end;

function TAtlasIdeVariablesStore.Items(const AProject: string): TAtlasScopedWatches;
begin
  Load;
  Result := FWatches.Items(AProject);
end;

procedure TAtlasIdeVariablesStore.Add(const AProject, AExpression: string);
begin
  Load;
  if FWatches.Add(AProject, AExpression, TAtlasWatchScope.Everywhere) then
  begin
    Save;
  end;
end;

procedure TAtlasIdeVariablesStore.Remove(const AProject, AExpression: string);
begin
  Load;
  if FWatches.Remove(AProject, AExpression) then
  begin
    Save;
  end;
end;

procedure TAtlasIdeVariablesStore.SetScope(const AProject, AExpression: string; const AScope: TAtlasWatchScope);
begin
  Load;
  if FWatches.SetScope(AProject, AExpression, AScope) then
  begin
    Save;
  end;
end;

end.
