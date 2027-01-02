/// <summary>Stand der Atlas-Spalte: oberer Editor, Überschreibungen vom Server, Glühbirne der Cursorzeile,
/// Probleme.</summary>
/// <remarks>
/// Überschreibungen (atlas.server.overrideMarks) merkt sie je Datei und
/// Textstand (#768). Fragt den Server nur, wenn er ohnehin läuft, und nach einer
/// Tipp-Pause; ist er beschäftigt oder weg, erst nach RetryMs wieder, nach
/// jedem weiteren Fehlschlag doppelt so lange (höchstens MaxRetryMs). Die
/// Glühbirne derselben Zeile fragt sie nach ActionTries Fehlschlägen erst
/// wieder, wenn sich Datei, Zeile oder Zeilentext ändern: Sonst lief eine
/// Zeile, die der Server nicht in der Frist beantwortet, im Leerlauf alle
/// paar Sekunden erneut ins Zeitlimit. Neue Antworten zeichnen den oberen
/// Editor neu. Nur im Hauptthread.
/// Überschreibungen und Glühbirne fragt eine Anfrage im Hintergrund
/// (TAtlasBackgroundRequest), höchstens eine zugleich. Wartete der
/// Hauptthread (etwa bis zu 800 ms), käme bei beschäftigtem Server keine Antwort
/// an, und die IDE hinge bei jedem Zeilenwechsel.</remarks>
unit Atlas.IDE.Editor.Gutter.Hosting.ColumnState;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Editor.GutterColumn,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.BackgroundRequest,
  Atlas.IDE.Base.Foundation.Problems;

type
  /// <summary>Laufende Sitzung oder nil; startet keinen Server.</summary>
  TAtlasGutterColumnSessionFunc = TFunc<TLspSession>;

  /// <summary>Zuletzt erfragte Glühbirne: Datei, Zeile und Zeilentext der Frage und ob es eine Aktion gibt.</summary>
  TAtlasGutterActionAsk = record
    FileName: string;
    Text: string;
    Line: Integer;
    Asked: Boolean;
    Found: Boolean;
    /// <summary>Fehlgeschlagene Fragen zu Datei, Zeile und Text.</summary>
    Failures: Integer;
  end;

  TAtlasIdeGutterColumnState = class
  public const
    cOverridesCommand = 'atlas.server.overrideMarks';
  private const
    cQuietMs = 600;
    cOverridesTimeoutMs = 5000;
    cActionsTimeoutMs = 5000;
    cFixesTimeoutMs = 3000;
    cActionTries = 2;
  private
    FSession: TAtlasGutterColumnSessionFunc;
    FProblemStore: IAtlasProblemStore;
    FRequest: TAtlasBackgroundRequest;
    FOptions: TAtlasGutterColumnOptions;
    // Oberer Editor und Tipp-Pause.
    FFileName: string;
    FText: string;
    FCaretLine: Integer;
    FChangedAt: UInt64;
    FRetry: TAtlasGutterRetry;
    // Überschreibungen vom Server.
    FFetchedFile: string;
    FFetchedText: string;
    FOverrides: TAtlasFileOverrides;
    // Glühbirne der Cursorzeile.
    FAction: TAtlasGutterActionAsk;
    // Probleme der Datei, neu gelesen bei neuer Version des Speichers.
    FProblemsFile: string;
    FProblemsVersion: Integer;
    FProblems: TArray<TAtlasProblem>;
    /// <summary>Laufende Sitzung; nil ohne Server.</summary>
    function Session: TLspSession;
    /// <summary>Merkt Datei, Text und Cursorzeile von AView; True, wenn sich etwas geändert hat.</summary>
    function Changed(const AView: IOTAEditView): Boolean;
    /// <summary>True nach der Tipp-Pause und außerhalb der Wartezeit nach einem Fehler.</summary>
    function Settled: Boolean;
    /// <summary>Zeigt die Spalte Befunde von AFileName aus einem älteren Stand des Problemspeichers?</summary>
    function ProblemsStale(const AFileName: string): Boolean;
    /// <summary>True, wenn die Glühbirne der Cursorzeile neu zu erfragen ist.</summary>
    function ActionDue: Boolean;
    /// <summary>Was fehlt, beim Server erfragen: Überschreibungen, sonst die Glühbirne; eine Anfrage
    /// zugleich.</summary>
    procedure FetchDue(ASession: TLspSession);
    /// <summary>Fragt die Überschreibungen der Datei beim Server an (atlas.server.overrideMarks).</summary>
    procedure FetchOverrides(ASession: TLspSession);
    /// <summary>Antwort auf FetchOverrides im Hauptthread; AOk = False: später neu versuchen.</summary>
    procedure OverridesFetched(AOk: Boolean; const AFileName, AText: string; const AOverrides: TAtlasFileOverrides);
    /// <summary>Fragt die Code-Aktionen der Cursorzeile an, ob sie eine Glühbirne bekommt.</summary>
    procedure FetchAction(ASession: TLspSession);
    /// <summary>Antwort auf FetchAction im Hauptthread; gilt nur, solange Datei, Zeile und Text gleich sind.</summary>
    procedure ActionFetched(AOk: Boolean; const AFileName, ALineText: string; ALine: Integer;
      const AFound: TArray<TLspCodeAction>);
  public
    /// <summary>AProblems: Befunde der Dateien (Base).</summary>
    constructor Create(const ASession: TAtlasGutterColumnSessionFunc; const AProblems: IAtlasProblemStore);
    destructor Destroy; override;
    /// <summary>Welche Arten die Spalte zeigt, aus den Einstellungen.</summary>
    procedure ReadOptions;
    /// <summary>Alles Gemerkte vergessen (Spalte aus).</summary>
    procedure Clear;
    /// <summary>Nach jedem Takt mit der obersten Ansicht: Änderungen merken, nach der Tipp-Pause den Server
    /// fragen.</summary>
    procedure Track(const AView: IOTAEditView);
    /// <summary>Probleme der Datei AFileName aus dem Problemspeicher; nur nach einer neuen Version neu
    /// gelesen.</summary>
    function ProblemsOf(const AFileName: string): TArray<TAtlasProblem>;
    /// <summary>Symbol des Befunds, der jetzt in Zeile ALine steht (#1818, verfolgte Zeilen).</summary>
    function ProblemSymbolAt(const AFileName: string; ALine: Integer): TAtlasGutterSymbol;
    /// <summary>Was die Spalte für Zeile ALine (0-basiert) zeigen kann; ALineText: Text der Zeile im Editor (nur
    /// mit AHasText).</summary>
    function LineOf(const AFileName: string; ALine: Integer; const ALineText: string; AHasText: Boolean;
      out AOverrides: TAtlasGutterOverrides): TAtlasGutterLine;
    /// <summary>Überschreibungen der Zeile ALine (0-basiert) aus der letzten Antwort.</summary>
    function OverridesAt(const AFileName: string; ALine: Integer; out AEntry: TAtlasGutterOverrides): Boolean;
    /// <summary>Methoden, die die Zeile überschreibt bzw. die sie überschreiben.</summary>
    function TargetsOf(const AFileName: string; ALine: Integer): TArray<TAtlasGutterTarget>;
    /// <summary>Korrekturen des Servers für AProblem; AError: Meldung, wenn der Server nicht antwortet.</summary>
    function Fixes(const AFileName: string; const AProblem: TAtlasProblem; out AError: string): TArray<TLspCodeAction>;
    /// <summary>Einstellungen der Spalte.</summary>
    property Options: TAtlasGutterColumnOptions read FOptions;
    /// <summary>Datei des oberen Editors.</summary>
    property FileName: string read FFileName;
  end;

implementation

uses
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.TextChanges,
  Atlas.IDE.Editor.Gutter.Hosting.RecursionMarks,
  Atlas.IDE.Editor.Gutter.Hosting.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.ToolsApi.EditorLines.Tracker,
  Atlas.ToolsApi.Editor.Windows,
  Atlas.ToolsApi.Designer.View,
  Atlas.Plugin.Editor.LineTracking;

{ TAtlasIdeGutterColumnState }

constructor TAtlasIdeGutterColumnState.Create(const ASession: TAtlasGutterColumnSessionFunc;
  const AProblems: IAtlasProblemStore);
begin
  inherited Create;
  FSession := ASession;
  FProblemStore := AProblems;
  FRequest := TAtlasBackgroundRequest.Create(TAtlasFeature.GutterColumn);
  FAction.Line := -1;
  FCaretLine := -1;
  FProblemsVersion := -1;
  FOptions := TAtlasGutterColumnOptions.All;
end;

destructor TAtlasIdeGutterColumnState.Destroy;
begin
  // Laufende Anfrage abwarten; ihre Antwort verfällt.
  FRequest.Free;
  inherited;
end;

function TAtlasIdeGutterColumnState.Session: TLspSession;
begin
  Result := TLspSession.From(FSession);
end;

function TAtlasIdeGutterColumnState.Changed(const AView: IOTAEditView): Boolean;
var
  mText: string;
begin
  mText := TAtlasEditorBuffer.Text(AView.Buffer);
  Result := not TPathKeys.Same(FFileName, AView.Buffer.FileName) or (FText <> mText) or
    (FCaretLine <> AView.CursorPos.Line - 1);
  if Result then
  begin
    FFileName := AView.Buffer.FileName;
    FText := mText;
    FCaretLine := AView.CursorPos.Line - 1;
    FChangedAt := TThread.GetTickCount64;
  end;
end;

function TAtlasIdeGutterColumnState.Settled: Boolean;
var
  mMoment: UInt64;
begin
  mMoment := TThread.GetTickCount64;
  Result := (mMoment - FChangedAt >= cQuietMs) and (mMoment >= FRetry.RetryAt);
end;

function TAtlasIdeGutterColumnState.ActionDue: Boolean;
begin
  Result := not FAction.Asked or not TPathKeys.Same(FAction.FileName, FFileName) or (FAction.Line <> FCaretLine) or
    (FAction.Text <> TAtlasRecursionMarks.LineOf(FText, FCaretLine));
end;

procedure TAtlasIdeGutterColumnState.FetchDue(ASession: TLspSession);
begin
  // Im Designer und auf der Willkommensseite ist die Spalte nicht zu sehen: keine Anfragen an den Server.
  if not TAtlasIdeDesignerView.CodeInFront(TAtlasIdeEditorWindows.TopEditor) then
  begin
    Exit;
  end;
  if FOptions.Overrides and not (TPathKeys.Same(FFetchedFile, FFileName) and (FFetchedText = FText)) then
  begin
    FetchOverrides(ASession);
  end;
  // Eine Anfrage zugleich: die Glühbirne im nächsten Takt.
  if FOptions.CodeActions and ActionDue and not FRequest.Busy then
  begin
    FetchAction(ASession);
  end;
end;

procedure TAtlasIdeGutterColumnState.FetchOverrides(ASession: TLspSession);
var
  mValues: TJSONArray;
  mArguments, mFileName, mText: string;
  mOverrides: TAtlasFileOverrides;
begin
  mValues := TJSONArray.Create;
  try
    mValues.Add(TLspSession.PathToUri(FFileName));
    mArguments := mValues.ToJSON;
  finally
    mValues.Free;
  end;
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  ASession.Sync(FFileName, FText);
  mFileName := FFileName;
  mText := FText;
  mOverrides := Default(TAtlasFileOverrides);
  // Server beschäftigt, weg oder zu alt (Befehl unbekannt, AOk = False): später noch einmal.
  FRequest.Start(
    ASession.Use.Guarded(
      procedure
      var
        mAnswer: TJSONValue;
      begin
        mAnswer := ASession.RunCommand(cOverridesCommand, mArguments, cOverridesTimeoutMs);
        try
          mOverrides := TAtlasFileOverrides.FromJson(mAnswer,
            function(AUri: string): string
            begin
              Result := TLspSession.UriToPath(AUri);
            end);
        finally
          mAnswer.Free;
        end;
      end),
    procedure(AOk: Boolean; const AError: string)
    begin
      OverridesFetched(AOk, mFileName, mText, mOverrides);
    end);
end;

procedure TAtlasIdeGutterColumnState.OverridesFetched(AOk: Boolean; const AFileName, AText: string;
  const AOverrides: TAtlasFileOverrides);
begin
  if not AOk then
  begin
    FRetry.Failed(TThread.GetTickCount64);
    Exit;
  end;
  FRetry.Succeeded;
  // Gilt für den gefragten Stand; ist der Text inzwischen anders, fragt Track neu.
  FOverrides := AOverrides;
  FFetchedFile := AFileName;
  FFetchedText := AText;
  TAtlasIdeEditorRefresh.RepaintTop;
end;

procedure TAtlasIdeGutterColumnState.FetchAction(ASession: TLspSession);
var
  mLineText, mFileName: string;
  mLine: Integer;
  mFound: TArray<TLspCodeAction>;
begin
  mLineText := TAtlasRecursionMarks.LineOf(FText, FCaretLine);
  // Neue Frage (andere Datei, Zeile oder Text): Fehlschläge der alten zählen nicht.
  if not TPathKeys.Same(FAction.FileName, FFileName) or (FAction.Line <> FCaretLine) or (FAction.Text <> mLineText) then
  begin
    FAction.Failures := 0;
  end;
  FAction.FileName := FFileName;
  FAction.Line := FCaretLine;
  FAction.Text := mLineText;
  FAction.Asked := True;
  // Im Hauptthread: Die Sitzung führt ihre Dokumentstände nicht threadsicher.
  ASession.Sync(FFileName, FText);
  mFileName := FFileName;
  mLine := FCaretLine;
  mFound := nil;
  FRequest.Start(
    ASession.Use.Guarded(
      procedure
      begin
        mFound := ASession.CodeActions(mFileName, TLspRange.Create(mLine, 0, mLine, Length(mLineText)),
          cActionsTimeoutMs);
      end),
    procedure(AOk: Boolean; const AError: string)
    begin
      ActionFetched(AOk, mFileName, mLineText, mLine, mFound);
    end);
end;

procedure TAtlasIdeGutterColumnState.ActionFetched(AOk: Boolean; const AFileName, ALineText: string; ALine: Integer;
  const AFound: TArray<TLspCodeAction>);
var
  mAction: TLspCodeAction;
  mHad: Boolean;
begin
  if AOk then
  begin
    FRetry.Succeeded;
  end
  else
  begin
    FRetry.Failed(TThread.GetTickCount64);
    // Ohne Antwort noch einmal fragen, sonst bliebe die Glühbirne aus, bis die Einfügemarke wandert; aber nicht
    // ohne Ende: Beantwortet der Server diese Zeile nicht in der Frist, rechnete er im Leerlauf immer wieder bis
    // ins Zeitlimit.
    if TPathKeys.Same(FAction.FileName, AFileName) and (FAction.Line = ALine) and (FAction.Text = ALineText) then
    begin
      Inc(FAction.Failures);
      FAction.Asked := FAction.Failures >= cActionTries;
    end;
  end;
  // Inzwischen eine andere Zeile gefragt: Diese Antwort gilt nicht mehr.
  if not TPathKeys.Same(FAction.FileName, AFileName) or (FAction.Line <> ALine) or (FAction.Text <> ALineText) then
  begin
    Exit;
  end;
  mHad := FAction.Found;
  FAction.Found := False;
  for mAction in AFound do
  begin
    FAction.Found := FAction.Found or (mAction.Disabled = '');
  end;
  if mHad or FAction.Found then
  begin
    TAtlasIdeEditorRefresh.RepaintTop;
  end;
end;

procedure TAtlasIdeGutterColumnState.ReadOptions;
var
  mSettings: TAtlasGutterColumnValues;
begin
  mSettings := TAtlasGutterColumnSettings.Current;
  FOptions.Problems := mSettings.GutterColumnProblems;
  FOptions.CodeActions := mSettings.GutterColumnCodeActions;
  FOptions.Overrides := mSettings.GutterColumnOverrides;
end;

procedure TAtlasIdeGutterColumnState.Clear;
begin
  FFetchedFile := '';
  FFetchedText := '';
  FOverrides := Default(TAtlasFileOverrides);
  FAction.FileName := '';
  FAction.Found := False;
  FAction.Asked := False;
  FProblemsFile := '';
  FProblems := nil;
  FFileName := '';
end;

function TAtlasIdeGutterColumnState.ProblemsStale(const AFileName: string): Boolean;
begin
  // Ohne Befundsymbole liest niemand die Befunde neu ein; die Version bliebe veraltet, und jeder Takt zeichnete
  // neu (#4579).
  Result := FOptions.Problems and FProblemStore.Available and TPathKeys.Same(FProblemsFile, AFileName) and
    (FProblemStore.Version <> FProblemsVersion);
end;

procedure TAtlasIdeGutterColumnState.Track(const AView: IOTAEditView);
var
  mSession: TLspSession;
begin
  if (AView = nil) or (AView.Buffer = nil) or not TAtlasGutterColumn.Handles(AView.Buffer.FileName) then
  begin
    Exit;
  end;
  // Neue Diagnosen: neu zeichnen, damit die Symbole folgen.
  if ProblemsStale(AView.Buffer.FileName) then
  begin
    TAtlasIdeEditorRefresh.RepaintTop;
  end;
  if Changed(AView) or not Settled or FRequest.Busy then
  begin
    Exit;
  end;
  mSession := Session;
  if mSession = nil then
  begin
    Exit;
  end;
  FetchDue(mSession);
end;

function TAtlasIdeGutterColumnState.ProblemsOf(const AFileName: string): TArray<TAtlasProblem>;
var
  mVersion: Integer;
begin
  Result := nil;
  if not FProblemStore.Available then
  begin
    Exit;
  end;
  mVersion := FProblemStore.Version;
  if not TPathKeys.Same(FProblemsFile, AFileName) or (FProblemsVersion <> mVersion) then
  begin
    FProblemsFile := AFileName;
    FProblemsVersion := mVersion;
    FProblems := FProblemStore.ForFile(AFileName);
  end;
  Result := FProblems;
end;

function TAtlasIdeGutterColumnState.ProblemSymbolAt(const AFileName: string; ALine: Integer): TAtlasGutterSymbol;
var
  mSource: Integer;
  mTracked: TAtlasTrackedLines;
begin
  // Marken folgen ihrer Zeile sofort (#1818): die Zuordnung, die der Zeichner der Befunde angemeldet hat.
  mTracked := nil;
  if FProblemStore.Available and TAtlasEditorSettings.TrackLinesOn then
  begin
    mTracked := TAtlasIdeLineTracker.Current(AFileName, TAtlasLineTracking.cProblems,
      FProblemStore.Stamp(AFileName));
  end;
  if not TAtlasIdeLineTracker.SourceAt(mTracked, ALine, mSource) then
  begin
    Exit(TAtlasGutterColumn.ProblemSymbol(nil, ALine));
  end;
  Result := TAtlasGutterColumn.ProblemSymbol(ProblemsOf(AFileName), mSource);
end;

function TAtlasIdeGutterColumnState.LineOf(const AFileName: string; ALine: Integer; const ALineText: string;
  AHasText: Boolean; out AOverrides: TAtlasGutterOverrides): TAtlasGutterLine;
begin
  Result := Default(TAtlasGutterLine);
  AOverrides := Default(TAtlasGutterOverrides);
  if FOptions.Problems then
  begin
    Result.Problem := ProblemSymbolAt(AFileName, ALine);
  end;
  if FOptions.CodeActions and FAction.Found and (ALine = FAction.Line) and
    TPathKeys.Same(AFileName, FAction.FileName) then
  begin
    Result.Action := not AHasText or TAtlasRecursionMarks.LineMatches(ALineText, FAction.Text);
  end;
  // Zeile seit dem Abruf geändert: Die Pfeile warten auf die nächste Antwort.
  if FOptions.Overrides and OverridesAt(AFileName, ALine, AOverrides) and
    (not AHasText or TAtlasRecursionMarks.LineMatches(ALineText, TAtlasRecursionMarks.LineOf(FFetchedText, ALine))) then
  begin
    Result.Overrides := Length(AOverrides.Overrides) > 0;
    Result.Overridden := Length(AOverrides.Overridden) > 0;
  end;
end;

function TAtlasIdeGutterColumnState.OverridesAt(const AFileName: string; ALine: Integer;
  out AEntry: TAtlasGutterOverrides): Boolean;
begin
  AEntry := Default(TAtlasGutterOverrides);
  Result := TPathKeys.Same(AFileName, FFetchedFile) and FOverrides.At(ALine, AEntry);
end;

function TAtlasIdeGutterColumnState.TargetsOf(const AFileName: string; ALine: Integer): TArray<TAtlasGutterTarget>;
var
  mEntry: TAtlasGutterOverrides;
begin
  Result := nil;
  if OverridesAt(AFileName, ALine, mEntry) then
  begin
    Result := mEntry.Overrides + mEntry.Overridden;
  end;
end;

function TAtlasIdeGutterColumnState.Fixes(const AFileName: string; const AProblem: TAtlasProblem;
  out AError: string): TArray<TLspCodeAction>;
var
  mSession: TLspSession;
begin
  Result := nil;
  AError := '';
  mSession := Session;
  if mSession = nil then
  begin
    Exit;
  end;
  try
    mSession.Sync(FFileName, FText);
    Result := mSession.CodeActions(AFileName, TLspRange.Create(AProblem.StartLine, AProblem.StartCharacter,
      AProblem.EndLine, AProblem.EndCharacter), cFixesTimeoutMs);
  except
    on E: ELspClientError do
    begin
      Result := nil;
      AError := E.Message;
    end;
  end;
end;

end.
