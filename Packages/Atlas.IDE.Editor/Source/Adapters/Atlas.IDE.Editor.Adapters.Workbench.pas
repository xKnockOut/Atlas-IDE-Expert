/// <summary>Befehle von Base für die Editor-Funktionen: Rückgängig, Ergebnisse, Probleme, Navigation, Debugwerte und
/// Menü.</summary>
/// <remarks>
/// Befehle von Base für die Editor-Funktionen (#2929): Rückgängig/Wiederholen (IAtlasUndoCommands), Suchen im
/// Ergebnisfenster (IAtlasResultsCommands), das Fenster „Atlas-Prüfung“ (IAtlasProblemsCommands) und die Befunde
/// der Dateien (IAtlasProblemStore), Sprünge im Verlauf und zwischen Austrittspunkten (IAtlasNavigationCommands) und
/// die Debugwerte im Hover (IAtlasDebugValueLookup), Fenster zum Navigieren (IAtlasNavigationWindows) und die
/// Änderungsmarken (IAtlasLineChangesLookup) und die Lage des Kontextmenüs samt Tipps und Erzeugen-Menü
/// (IAtlasEditorMenuState).
/// Atlas.IDE.Editor.Shell.Composition.Start setzt die Quellen beim Start (Use) und nimmt sie beim Abbau zurück.
/// Ohne Quelle tun die Befehle nichts, Abfragen liefern False bzw. nichts. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Adapters.Workbench;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Base.Foundation.Undo,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Base.Foundation.Navigation,
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.EditorMenu;

type
  TAtlasUndoCommands = class
  private class var
    FSource: IAtlasUndoCommands;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasUndoCommands); static;
    /// <summary>Letzte Änderung von Atlas rückgängig machen.</summary>
    class procedure UndoLast; static;
    /// <summary>Zuletzt rückgängig gemachte Änderung wiederholen.</summary>
    class procedure RedoLast; static;
  end;

  TAtlasResultsCommands = class
  private class var
    FSource: IAtlasResultsCommands;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasResultsCommands); static;
    /// <summary>Verwendungen des Symbols am Cursor im Ergebnisfenster.</summary>
    class procedure FindReferences; static;
    /// <summary>Implementierungen des Symbols am Cursor im Ergebnisfenster.</summary>
    class procedure FindImplementations; static;
    /// <summary>Aufrufdiagramm erlaubt? Ohne Quelle False.</summary>
    class function CallDiagramAllowed: Boolean; static;
    /// <summary>Aufrufdiagramm der Routine am Cursor.</summary>
    class procedure ShowCallDiagram; static;
    /// <summary>Auswirkungen anzeigen erlaubt? Ohne Quelle False.</summary>
    class function ImpactAllowed: Boolean; static;
    /// <summary>Auswirkungen des Symbols am Cursor.</summary>
    class procedure ShowImpact; static;
    /// <summary>Verwendungen von AName an der Stelle (0-basiert); ADone erhält die Zahl der Treffer.</summary>
    class procedure ShowReferences(const AFileName: string; ALine, ACharacter: Integer; const AName: string;
      const ADone: TProc<Integer>); static;
    /// <summary>Stellvertreter für die Features: reicht jeden Aufruf an die jeweils gesetzte Quelle weiter.</summary>
    class function Proxy: IAtlasResultsCommands; static;
  end;

  TAtlasProblemsCommands = class
  private class var
    FSource: IAtlasProblemsCommands;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasProblemsCommands); static;
    /// <summary>Fenster „Atlas-Prüfung“ zeigen.</summary>
    class procedure ShowWindow; static;
    /// <summary>Nächster bzw. vorheriger Befund im sichtbaren Fenster; ohne Quelle False.</summary>
    class function StepWindow(AForward: Boolean): Boolean; static;
    /// <summary>Obere Datei jetzt prüfen.</summary>
    class procedure CheckFileNow; static;
  end;

  TAtlasEditorProblems = class
  private class var
    FSource: IAtlasProblemStore;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasProblemStore); static;
    /// <summary>Läuft ein Controller mit Problemspeicher? Ohne Quelle False.</summary>
    class function Available: Boolean; static;
    /// <summary>Wächst mit jeder Änderung; -1 ohne Quelle oder Controller.</summary>
    class function Version: Integer; static;
    /// <summary>Alle Befunde der Datei.</summary>
    class function ForFile(const AFileName: string): TArray<TAtlasProblem>; static;
    /// <summary>Stand der Befunde der Datei; 0 ohne Eintrag.</summary>
    class function Stamp(const AFileName: string): Integer; static;
    /// <summary>Zeile ALine (0-basiert) des geprüften Textes; False, wenn er nicht bekannt ist.</summary>
    class function LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean; static;
    /// <summary>Inaktive {$IFDEF}-Zweige der Datei.</summary>
    class function Inactive(const AFileName: string): TArray<TAtlasProblem>; static;
    /// <summary>Ungenutzte uses-Einträge der Datei.</summary>
    class function UnusedUses(const AFileName: string): TArray<TAtlasProblem>; static;
    /// <summary>Spalten inaktiver Bereiche in der Zeile (0-basiert).</summary>
    class function InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
      static;
    /// <summary>Spalten ungenutzter uses-Einträge in der Zeile (0-basiert).</summary>
    class function UsesSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>; static;
    /// <summary>Spalten verschiebbarer uses-Einträge in der Zeile (0-basiert).</summary>
    class function MovableSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
      static;
    /// <summary>Stellvertreter für die Features: reicht jeden Aufruf an die jeweils gesetzte Quelle weiter.</summary>
    class function Proxy: IAtlasProblemStore; static;
  end;

  TAtlasNavigationCommands = class
  private class var
    FSource: IAtlasNavigationCommands;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasNavigationCommands); static;
    /// <summary>Im Verlauf zurück springen.</summary>
    class procedure GoBack; static;
    /// <summary>Im Verlauf vor springen.</summary>
    class procedure GoForward; static;
    /// <summary>Zur letzten Änderung springen.</summary>
    class procedure GoLastEdit; static;
    /// <summary>Gibt es einen Schritt zurück? Ohne Quelle False.</summary>
    class function CanGoBack: Boolean; static;
    /// <summary>Gibt es einen Schritt vor? Ohne Quelle False.</summary>
    class function CanGoForward: Boolean; static;
    /// <summary>Zum nächsten (ABackward: vorherigen) Austrittspunkt; ohne Quelle False.</summary>
    class function TryExitPointJump(ABackward: Boolean): Boolean; static;
  end;

  TAtlasDebugValues = class
  private class var
    FSource: IAtlasDebugValueLookup;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasDebugValueLookup); static;
    /// <summary>Angemeldete Quelle der Debugwerte; nil ohne Quelle oder Modul.</summary>
    class function Current: IAtlasDebugValueSource; static;
    /// <summary>Ist mit einer Quelle ein Prozess angehalten?</summary>
    class function Stopped: Boolean; static;
    /// <summary>Ergänzungen des Debuggers zum Wert im Hover; False ohne Quelle oder Modul.</summary>
    class function Details(out ADetails: IAtlasDebugValueDetails): Boolean; static;
    /// <summary>Stellvertreter für die Features: reicht jeden Aufruf an die jeweils gesetzte Quelle weiter.</summary>
    class function Proxy: IAtlasDebugValueLookup; static;
  end;

  TAtlasNavigationWindows = class
  private class var
    FSource: IAtlasNavigationWindows;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasNavigationWindows); static;
    /// <summary>Schnellöffnen.</summary>
    class procedure ShowQuickOpen; static;
    /// <summary>Vorschau der Deklaration am Cursor.</summary>
    class procedure PeekDefinition; static;
    /// <summary>Vorschau der Verwendungen am Cursor.</summary>
    class procedure PeekReferences; static;
    /// <summary>Liste der Meldungen.</summary>
    class procedure ShowNotifications; static;
    /// <summary>Brotkrumenleiste fokussieren.</summary>
    class procedure FocusBreadcrumbs; static;
    /// <summary>Neue Zeile am Ende des Abschnitts am Cursor.</summary>
    class procedure AppendSectionLine; static;
    /// <summary>Gegenstück neben dem Editor ein- bzw. ausschalten.</summary>
    class procedure ToggleCounterpart; static;
  end;

  TAtlasEditorLineChanges = class
  private class var
    FSource: IAtlasLineChangesLookup;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasLineChangesLookup); static;
    /// <summary>Sind die Änderungsmarken eingeschaltet? Ohne Quelle False.</summary>
    class function Enabled: Boolean; static;
    /// <summary>Cursor auf die nächste (AForward) bzw. vorige Änderung.</summary>
    class procedure GoToChange(AForward: Boolean); static;
    /// <summary>Letzter Vergleich für AFileName; False ohne Quelle oder Vergleich.</summary>
    class function Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList;
      out ALineCount: Integer): Boolean; static;
    /// <summary>Stellvertreter für die Features: reicht jeden Aufruf an die jeweils gesetzte Quelle weiter.</summary>
    class function Proxy: IAtlasLineChangesLookup; static;
  end;

  TAtlasEditorMenuState = class
  private class var
    FSource: IAtlasEditorMenuState;
  public
    /// <summary>Quelle setzen (nil: zurücknehmen).</summary>
    class procedure Use(const ASource: IAtlasEditorMenuState); static;
    /// <summary>Lage aus der IDE neu lesen.</summary>
    class procedure Refresh; static;
    /// <summary>Passt AWhen zur Lage? Ohne Quelle True (alle Einträge sichtbar).</summary>
    class function Applies(const AWhen: TAtlasMenuWhen): Boolean; static;
    /// <summary>Wird das Untermenü AKey gezeigt? Ohne Quelle True.</summary>
    class function GroupShown(const AKey: string): Boolean; static;
    /// <summary>Zahl der Befunde der Datei; ohne Quelle 0.</summary>
    class function ProblemCount: Integer; static;
    /// <summary>Befehl AId lief per Menü oder Palette.</summary>
    class procedure CommandInvoked(const AId: string); static;
    /// <summary>Erzeugen-Menü öffnen.</summary>
    class procedure ShowGenerate; static;
    /// <summary>Stellvertreter für die Features: reicht jeden Aufruf an die jeweils gesetzte Quelle weiter.</summary>
    class function Proxy: IAtlasEditorMenuState; static;
  end;

implementation

type
  TResultsProxy = class(TInterfacedObject, IAtlasResultsCommands)
  public
    procedure FindReferences;
    procedure FindImplementations;
    function CallDiagramAllowed: Boolean;
    procedure ShowCallDiagram;
    function ImpactAllowed: Boolean;
    procedure ShowImpact;
    procedure ShowReferences(const AFileName: string; ALine, ACharacter: Integer; const AName: string;
      const ADone: TProc<Integer>);
  end;

  TProblemsProxy = class(TInterfacedObject, IAtlasProblemStore)
  public
    function Available: Boolean;
    function Version: Integer;
    function ForFile(const AFileName: string): TArray<TAtlasProblem>;
    function Stamp(const AFileName: string): Integer;
    function LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
    function Inactive(const AFileName: string): TArray<TAtlasProblem>;
    function UnusedUses(const AFileName: string): TArray<TAtlasProblem>;
    function InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
    function UsesSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
    function MovableSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
  end;

  TDebugValuesProxy = class(TInterfacedObject, IAtlasDebugValueLookup)
  public
    function Source: IAtlasDebugValueSource;
    function Details(out ADetails: IAtlasDebugValueDetails): Boolean;
  end;

  TLineChangesProxy = class(TInterfacedObject, IAtlasLineChangesLookup)
  public
    function Current: IAtlasLineChanges;
  end;

  TMenuStateProxy = class(TInterfacedObject, IAtlasEditorMenuState)
  public
    procedure Refresh;
    function Applies(const AWhen: TAtlasMenuWhen): Boolean;
    function GroupShown(const AKey: string): Boolean;
    function ProblemCount: Integer;
    procedure CommandInvoked(const AId: string);
    procedure ShowGenerate;
  end;

{ TResultsProxy }

procedure TResultsProxy.FindReferences;
begin
  TAtlasResultsCommands.FindReferences;
end;

procedure TResultsProxy.FindImplementations;
begin
  TAtlasResultsCommands.FindImplementations;
end;

function TResultsProxy.CallDiagramAllowed: Boolean;
begin
  Result := TAtlasResultsCommands.CallDiagramAllowed;
end;

procedure TResultsProxy.ShowCallDiagram;
begin
  TAtlasResultsCommands.ShowCallDiagram;
end;

function TResultsProxy.ImpactAllowed: Boolean;
begin
  Result := TAtlasResultsCommands.ImpactAllowed;
end;

procedure TResultsProxy.ShowImpact;
begin
  TAtlasResultsCommands.ShowImpact;
end;

procedure TResultsProxy.ShowReferences(const AFileName: string; ALine, ACharacter: Integer; const AName: string;
  const ADone: TProc<Integer>);
begin
  TAtlasResultsCommands.ShowReferences(AFileName, ALine, ACharacter, AName, ADone);
end;

{ TProblemsProxy }

function TProblemsProxy.Available: Boolean;
begin
  Result := TAtlasEditorProblems.Available;
end;

function TProblemsProxy.Version: Integer;
begin
  Result := TAtlasEditorProblems.Version;
end;

function TProblemsProxy.ForFile(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := TAtlasEditorProblems.ForFile(AFileName);
end;

function TProblemsProxy.Stamp(const AFileName: string): Integer;
begin
  Result := TAtlasEditorProblems.Stamp(AFileName);
end;

function TProblemsProxy.LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
begin
  Result := TAtlasEditorProblems.LineText(AFileName, ALine, AText);
end;

function TProblemsProxy.Inactive(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := TAtlasEditorProblems.Inactive(AFileName);
end;

function TProblemsProxy.UnusedUses(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := TAtlasEditorProblems.UnusedUses(AFileName);
end;

function TProblemsProxy.InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
begin
  Result := TAtlasEditorProblems.InactiveSpans(AFileName, ALine, ATabWidth);
end;

function TProblemsProxy.UsesSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
begin
  Result := TAtlasEditorProblems.UsesSpans(AFileName, ALine, ATabWidth);
end;

function TProblemsProxy.MovableSpans(const AFileName: string; ALine, ATabWidth: Integer): TArray<TAtlasColumnSpan>;
begin
  Result := TAtlasEditorProblems.MovableSpans(AFileName, ALine, ATabWidth);
end;

{ TDebugValuesProxy }

function TDebugValuesProxy.Source: IAtlasDebugValueSource;
begin
  Result := TAtlasDebugValues.Current;
end;

function TDebugValuesProxy.Details(out ADetails: IAtlasDebugValueDetails): Boolean;
begin
  Result := TAtlasDebugValues.Details(ADetails);
end;

{ TLineChangesProxy }

function TLineChangesProxy.Current: IAtlasLineChanges;
begin
  Result := nil;
  if TAtlasEditorLineChanges.FSource <> nil then
  begin
    Result := TAtlasEditorLineChanges.FSource.Current;
  end;
end;

{ TMenuStateProxy }

procedure TMenuStateProxy.Refresh;
begin
  TAtlasEditorMenuState.Refresh;
end;

function TMenuStateProxy.Applies(const AWhen: TAtlasMenuWhen): Boolean;
begin
  Result := TAtlasEditorMenuState.Applies(AWhen);
end;

function TMenuStateProxy.GroupShown(const AKey: string): Boolean;
begin
  Result := TAtlasEditorMenuState.GroupShown(AKey);
end;

function TMenuStateProxy.ProblemCount: Integer;
begin
  Result := TAtlasEditorMenuState.ProblemCount;
end;

procedure TMenuStateProxy.CommandInvoked(const AId: string);
begin
  TAtlasEditorMenuState.CommandInvoked(AId);
end;

procedure TMenuStateProxy.ShowGenerate;
begin
  TAtlasEditorMenuState.ShowGenerate;
end;

{ Stellvertreter }

class function TAtlasEditorMenuState.Proxy: IAtlasEditorMenuState;
begin
  Result := TMenuStateProxy.Create;
end;

class function TAtlasResultsCommands.Proxy: IAtlasResultsCommands;
begin
  Result := TResultsProxy.Create;
end;

class function TAtlasEditorProblems.Proxy: IAtlasProblemStore;
begin
  Result := TProblemsProxy.Create;
end;

class function TAtlasDebugValues.Proxy: IAtlasDebugValueLookup;
begin
  Result := TDebugValuesProxy.Create;
end;

class function TAtlasEditorLineChanges.Proxy: IAtlasLineChangesLookup;
begin
  Result := TLineChangesProxy.Create;
end;

{ TAtlasUndoCommands }

class procedure TAtlasUndoCommands.Use(const ASource: IAtlasUndoCommands);
begin
  FSource := ASource;
end;

class procedure TAtlasUndoCommands.UndoLast;
begin
  if FSource <> nil then
  begin
    FSource.UndoLast;
  end;
end;

class procedure TAtlasUndoCommands.RedoLast;
begin
  if FSource <> nil then
  begin
    FSource.RedoLast;
  end;
end;

{ TAtlasResultsCommands }

class procedure TAtlasResultsCommands.Use(const ASource: IAtlasResultsCommands);
begin
  FSource := ASource;
end;

class procedure TAtlasResultsCommands.FindReferences;
begin
  if FSource <> nil then
  begin
    FSource.FindReferences;
  end;
end;

class procedure TAtlasResultsCommands.FindImplementations;
begin
  if FSource <> nil then
  begin
    FSource.FindImplementations;
  end;
end;

class function TAtlasResultsCommands.CallDiagramAllowed: Boolean;
begin
  Result := (FSource <> nil) and FSource.CallDiagramAllowed;
end;

class procedure TAtlasResultsCommands.ShowCallDiagram;
begin
  if FSource <> nil then
  begin
    FSource.ShowCallDiagram;
  end;
end;

class function TAtlasResultsCommands.ImpactAllowed: Boolean;
begin
  Result := (FSource <> nil) and FSource.ImpactAllowed;
end;

class procedure TAtlasResultsCommands.ShowImpact;
begin
  if FSource <> nil then
  begin
    FSource.ShowImpact;
  end;
end;

class procedure TAtlasResultsCommands.ShowReferences(const AFileName: string; ALine, ACharacter: Integer;
  const AName: string; const ADone: TProc<Integer>);
begin
  if FSource <> nil then
  begin
    FSource.ShowReferences(AFileName, ALine, ACharacter, AName, ADone);
  end;
end;

{ TAtlasProblemsCommands }

class procedure TAtlasProblemsCommands.Use(const ASource: IAtlasProblemsCommands);
begin
  FSource := ASource;
end;

class procedure TAtlasProblemsCommands.ShowWindow;
begin
  if FSource <> nil then
  begin
    FSource.ShowWindow;
  end;
end;

class function TAtlasProblemsCommands.StepWindow(AForward: Boolean): Boolean;
begin
  Result := (FSource <> nil) and FSource.StepWindow(AForward);
end;

class procedure TAtlasProblemsCommands.CheckFileNow;
begin
  if FSource <> nil then
  begin
    FSource.CheckFileNow;
  end;
end;

{ TAtlasEditorProblems }

class procedure TAtlasEditorProblems.Use(const ASource: IAtlasProblemStore);
begin
  FSource := ASource;
end;

class function TAtlasEditorProblems.Available: Boolean;
begin
  Result := (FSource <> nil) and FSource.Available;
end;

class function TAtlasEditorProblems.Version: Integer;
begin
  Result := -1;
  if FSource <> nil then
  begin
    Result := FSource.Version;
  end;
end;

class function TAtlasEditorProblems.ForFile(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.ForFile(AFileName);
  end;
end;

class function TAtlasEditorProblems.Stamp(const AFileName: string): Integer;
begin
  Result := 0;
  if FSource <> nil then
  begin
    Result := FSource.Stamp(AFileName);
  end;
end;

class function TAtlasEditorProblems.LineText(const AFileName: string; ALine: Integer; out AText: string): Boolean;
begin
  AText := '';
  Result := (FSource <> nil) and FSource.LineText(AFileName, ALine, AText);
end;

class function TAtlasEditorProblems.Inactive(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.Inactive(AFileName);
  end;
end;

class function TAtlasEditorProblems.UnusedUses(const AFileName: string): TArray<TAtlasProblem>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.UnusedUses(AFileName);
  end;
end;

class function TAtlasEditorProblems.InactiveSpans(const AFileName: string; ALine, ATabWidth: Integer):
  TArray<TAtlasColumnSpan>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.InactiveSpans(AFileName, ALine, ATabWidth);
  end;
end;

class function TAtlasEditorProblems.UsesSpans(const AFileName: string; ALine, ATabWidth: Integer):
  TArray<TAtlasColumnSpan>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.UsesSpans(AFileName, ALine, ATabWidth);
  end;
end;

class function TAtlasEditorProblems.MovableSpans(const AFileName: string; ALine, ATabWidth: Integer):
  TArray<TAtlasColumnSpan>;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.MovableSpans(AFileName, ALine, ATabWidth);
  end;
end;

{ TAtlasNavigationCommands }

class procedure TAtlasNavigationCommands.Use(const ASource: IAtlasNavigationCommands);
begin
  FSource := ASource;
end;

class procedure TAtlasNavigationCommands.GoBack;
begin
  if FSource <> nil then
  begin
    FSource.GoBack;
  end;
end;

class procedure TAtlasNavigationCommands.GoForward;
begin
  if FSource <> nil then
  begin
    FSource.GoForward;
  end;
end;

class procedure TAtlasNavigationCommands.GoLastEdit;
begin
  if FSource <> nil then
  begin
    FSource.GoLastEdit;
  end;
end;

class function TAtlasNavigationCommands.CanGoBack: Boolean;
begin
  Result := (FSource <> nil) and FSource.CanGoBack;
end;

class function TAtlasNavigationCommands.CanGoForward: Boolean;
begin
  Result := (FSource <> nil) and FSource.CanGoForward;
end;

class function TAtlasNavigationCommands.TryExitPointJump(ABackward: Boolean): Boolean;
begin
  Result := (FSource <> nil) and FSource.TryExitPointJump(ABackward);
end;

{ TAtlasDebugValues }

class procedure TAtlasDebugValues.Use(const ASource: IAtlasDebugValueLookup);
begin
  FSource := ASource;
end;

class function TAtlasDebugValues.Current: IAtlasDebugValueSource;
begin
  Result := nil;
  if FSource <> nil then
  begin
    Result := FSource.Source;
  end;
end;

class function TAtlasDebugValues.Stopped: Boolean;
var
  mSource: IAtlasDebugValueSource;
begin
  mSource := Current;
  Result := (mSource <> nil) and mSource.Stopped;
end;

class function TAtlasDebugValues.Details(out ADetails: IAtlasDebugValueDetails): Boolean;
begin
  ADetails := nil;
  Result := (FSource <> nil) and FSource.Details(ADetails);
end;

{ TAtlasNavigationWindows }

class procedure TAtlasNavigationWindows.Use(const ASource: IAtlasNavigationWindows);
begin
  FSource := ASource;
end;

class procedure TAtlasNavigationWindows.ShowQuickOpen;
begin
  if FSource <> nil then
  begin
    FSource.ShowQuickOpen;
  end;
end;

class procedure TAtlasNavigationWindows.PeekDefinition;
begin
  if FSource <> nil then
  begin
    FSource.PeekDefinition;
  end;
end;

class procedure TAtlasNavigationWindows.PeekReferences;
begin
  if FSource <> nil then
  begin
    FSource.PeekReferences;
  end;
end;

class procedure TAtlasNavigationWindows.ShowNotifications;
begin
  if FSource <> nil then
  begin
    FSource.ShowNotifications;
  end;
end;

class procedure TAtlasNavigationWindows.FocusBreadcrumbs;
begin
  if FSource <> nil then
  begin
    FSource.FocusBreadcrumbs;
  end;
end;

class procedure TAtlasNavigationWindows.AppendSectionLine;
begin
  if FSource <> nil then
  begin
    FSource.AppendSectionLine;
  end;
end;

class procedure TAtlasNavigationWindows.ToggleCounterpart;
begin
  if FSource <> nil then
  begin
    FSource.ToggleCounterpart;
  end;
end;

{ TAtlasEditorLineChanges }

class procedure TAtlasEditorLineChanges.Use(const ASource: IAtlasLineChangesLookup);
begin
  FSource := ASource;
end;

class function TAtlasEditorLineChanges.Enabled: Boolean;
begin
  Result := (FSource <> nil) and FSource.Current.Enabled;
end;

class procedure TAtlasEditorLineChanges.GoToChange(AForward: Boolean);
begin
  if FSource <> nil then
  begin
    FSource.Current.GoToChange(AForward);
  end;
end;

class function TAtlasEditorLineChanges.Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList;
  out ALineCount: Integer): Boolean;
begin
  AChanges := nil;
  ALineCount := 0;
  Result := (FSource <> nil) and FSource.Current.Snapshot(AFileName, AChanges, ALineCount);
end;

{ TAtlasEditorMenuState }

class procedure TAtlasEditorMenuState.Use(const ASource: IAtlasEditorMenuState);
begin
  FSource := ASource;
end;

class procedure TAtlasEditorMenuState.Refresh;
begin
  if FSource <> nil then
  begin
    FSource.Refresh;
  end;
end;

class function TAtlasEditorMenuState.Applies(const AWhen: TAtlasMenuWhen): Boolean;
begin
  Result := (FSource = nil) or FSource.Applies(AWhen);
end;

class function TAtlasEditorMenuState.GroupShown(const AKey: string): Boolean;
begin
  Result := (FSource = nil) or FSource.GroupShown(AKey);
end;

class function TAtlasEditorMenuState.ProblemCount: Integer;
begin
  Result := 0;
  if FSource <> nil then
  begin
    Result := FSource.ProblemCount;
  end;
end;

class procedure TAtlasEditorMenuState.CommandInvoked(const AId: string);
begin
  if FSource <> nil then
  begin
    FSource.CommandInvoked(AId);
  end;
end;

class procedure TAtlasEditorMenuState.ShowGenerate;
begin
  if FSource <> nil then
  begin
    FSource.ShowGenerate;
  end;
end;

end.
