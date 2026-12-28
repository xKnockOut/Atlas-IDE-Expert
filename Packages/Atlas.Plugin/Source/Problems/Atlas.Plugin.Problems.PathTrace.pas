/// <summary>Weg zu einem Datenflussbefund im Editor, ohne VCL und Open Tools API: Schritte, Marken und Folgen der
/// Schreibmarke.</summary>
/// <remarks>
/// Weg zu einem Datenflussbefund im Editor (#2574), ohne VCL und Open Tools API: Der Befund einer Regel wie
/// use-after-free trägt seinen Weg (TAtlasProblem.Path: Bedingung, Schleife, Freigabe, Zugriff). Hier steht, was
/// angezeigt wird, solange er gezeigt wird:
/// - Marken ①②③ an den Zeilen der Schritte in der gezeigten Datei (Marks, MarksOnLine), der aktuelle Schritt
///   hervorgehoben (TAtlasPathMark.Current);
/// - der Schritt, zu dem die Leiste „◀ Schritt n von m ▶ ✕“ springt (Next, Previous, StepFileName, Current);
/// - wann der Weg erscheint und wieder verschwindet (Follow): Steht die Schreibmarke auf einem Befund mit Weg,
///   erscheint er; er bleibt, solange die Schreibmarke auf dem Befund oder einer Schrittzeile steht, und endet,
///   sobald sie woanders steht. Esc und ✕ (Stop) blenden ihn aus; auf demselben Befund erscheint er erst wieder,
///   wenn die Schreibmarke ihn verlassen hat. Auf Wunsch (Start mit APinned, „Pfad zeigen“ im Hover) bleibt er bis
///   zum Schließen.
/// Ob der Weg gezeigt wird, bestimmt problems.findingPath; der Aufrufer übergibt es an Follow.
/// </remarks>
unit Atlas.Plugin.Problems.PathTrace;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract;

type
  /// <summary>Marke eines Schritts in einer Zeile der Datei (Zeile und Zeichen 0-basiert).</summary>
  TAtlasPathMark = record
    /// <summary>Nummer des Schritts ab 1 (①, ②, …).</summary>
    Number: Integer;
    Line: Integer;
    Character: Integer;
    /// <summary>Ende des Bereichs in der Zeile; High(Integer) bis zum Zeilenende, wenn der Schritt weitergeht.
    /// </summary>
    EndCharacter: Integer;
    Kind: TAtlasProblemStepKind;
    Message: string;
    /// <summary>Der Schritt, den die Leiste gerade zeigt.</summary>
    Current: Boolean;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Folge von Follow: nichts geändert, ein Weg erscheint (auch der eines anderen Befunds), der Weg
  /// endet.</summary>
  TAtlasPathFollow = (Unchanged, Started, Ended);
  {$SCOPEDENUMS OFF}

  TAtlasPathTrace = class
  public const
    /// <summary>Ein Weg mit weniger Schritten sagt nicht mehr als die Meldung.</summary>
    cMinSteps = 2;
  private
    FFileName: string;
    FProblem: TAtlasProblem;
    FActive: Boolean;
    FStep: Integer;
    FPinned: Boolean;
    FDismissed: string;
    /// <summary>Zahl der Schritte des gezeigten Wegs; 0 ohne Weg.</summary>
    function GetCount: Integer;
    /// <summary>Liegt der Schritt AStep in AFileName (ohne Datei: in der geprüften Datei)?</summary>
    function InFile(const AStep: TAtlasProblemStep; const AFileName: string): Boolean;
    /// <summary>Liegt ein Schritt des Wegs in Zeile ALine von AFileName?</summary>
    function OnStepLine(const AFileName: string; ALine: Integer): Boolean;
    /// <summary>Zeigt der Weg gerade den Befund AProblem in AFileName?</summary>
    function SameFinding(const AFileName: string; const AProblem: TAtlasProblem): Boolean;
    /// <summary>Zeigt den Weg von AProblem in AFileName ab dem ersten Schritt; APinned: bleibt bis Stop.</summary>
    procedure Open(const AFileName: string; const AProblem: TAtlasProblem; APinned: Boolean);
    /// <summary>Der Befund an der Schreibmarke, der einen Weg hat (der gezeigte zuerst); False ohne.</summary>
    function Pick(const AFileName: string; const AAtCaret: TArray<TAtlasProblem>; out AHit: TAtlasProblem): Boolean;
    /// <summary>Follow bei gezeigtem Weg: bleibt, wechselt zu AHit oder endet.</summary>
    function FollowShown(const AFileName: string; ALine: Integer; const AHit: TAtlasProblem;
      AFound, AEnabled: Boolean): TAtlasPathFollow;
  public
    /// <summary>Ohne gezeigten Weg.</summary>
    constructor Create;
    /// <summary>Hat der Befund einen Weg, der gezeigt werden kann?</summary>
    class function HasPath(const AProblem: TAtlasProblem): Boolean; static;
    /// <summary>Kennung eines Befunds in einer Datei; ändert sich, wenn er wandert oder sich seine Meldung ändert.
    /// </summary>
    class function KeyOf(const AFileName: string; const AProblem: TAtlasProblem): string; static;
    /// <summary>Zeigt den Weg von AProblem in AFileName; beginnt beim ersten Schritt. APinned: bleibt bis Stop.
    /// Ein Befund ohne Weg ändert nichts.</summary>
    procedure Start(const AFileName: string; const AProblem: TAtlasProblem; APinned: Boolean);
    /// <summary>Blendet den Weg aus (Esc, ✕); derselbe Befund erscheint nicht von selbst wieder, bis die
    /// Schreibmarke ihn verlassen hat.</summary>
    procedure Stop;
    /// <summary>Nächster Schritt; False am Ende oder ohne Weg.</summary>
    function Next: Boolean;
    /// <summary>Voriger Schritt; False am Anfang oder ohne Weg.</summary>
    function Previous: Boolean;
    /// <summary>Gibt es einen nächsten Schritt?</summary>
    function CanNext: Boolean;
    /// <summary>Gibt es einen vorigen Schritt?</summary>
    function CanPrevious: Boolean;
    /// <summary>Der gezeigte Schritt; leer ohne Weg.</summary>
    function Current: TAtlasProblemStep;
    /// <summary>Datei des Schritts AIndex (0-basiert): die geprüfte, wenn er keine nennt; '' außerhalb.</summary>
    function StepFileName(AIndex: Integer): string;
    /// <summary>Marken der Schritte in AFileName, in der Reihenfolge des Wegs.</summary>
    function Marks(const AFileName: string): TArray<TAtlasPathMark>;
    /// <summary>Marken in der Zeile ALine (0-basiert) von AFileName.</summary>
    function MarksOnLine(const AFileName: string; ALine: Integer): TArray<TAtlasPathMark>;
    /// <summary>Folgt der Schreibmarke: ALine ist ihre Zeile in AFileName (0-basiert), AAtCaret sind die Befunde,
    /// die sie berühren (der Aufrufer kennt den Problemspeicher). AEnabled = problems.findingPath. Ein Befund ohne
    /// Weg zählt nicht.</summary>
    function Follow(const AFileName: string; ALine: Integer; const AAtCaret: TArray<TAtlasProblem>;
      AEnabled: Boolean): TAtlasPathFollow;
    /// <summary>Wird ein Weg gezeigt?</summary>
    property Active: Boolean read FActive;
    /// <summary>Bleibt der Weg bis Stop stehen?</summary>
    property Pinned: Boolean read FPinned;
    /// <summary>Gezeigter Schritt (0-basiert); -1 ohne Weg.</summary>
    property Step: Integer read FStep;
    /// <summary>Zahl der Schritte; 0 ohne Weg.</summary>
    property Count: Integer read GetCount;
    /// <summary>Befund des gezeigten Wegs.</summary>
    property Problem: TAtlasProblem read FProblem;
    /// <summary>Datei des gezeigten Befunds.</summary>
    property FileName: string read FFileName;
  end;

implementation

uses
  System.Math,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Lsp.Uris;

{ TAtlasPathTrace }

constructor TAtlasPathTrace.Create;
begin
  inherited Create;
  FStep := -1;
end;

class function TAtlasPathTrace.HasPath(const AProblem: TAtlasProblem): Boolean;
begin
  Result := Length(AProblem.Path) >= cMinSteps;
end;

class function TAtlasPathTrace.KeyOf(const AFileName: string; const AProblem: TAtlasProblem): string;
begin
  Result := TPathKeys.KeyOf(AFileName) + '|' + AProblem.Code + '|' + IntToStr(AProblem.StartLine) + ':' +
    IntToStr(AProblem.StartCharacter) + '|' + AProblem.Message;
end;

function TAtlasPathTrace.GetCount: Integer;
begin
  Result := 0;
  if FActive then
  begin
    Result := Length(FProblem.Path);
  end;
end;

function TAtlasPathTrace.InFile(const AStep: TAtlasProblemStep; const AFileName: string): Boolean;
begin
  if AStep.Uri = '' then
  begin
    Result := TPathKeys.Same(FFileName, AFileName);
  end
  else
  begin
    Result := TPathKeys.Same(TLspUris.ToPath(AStep.Uri), AFileName);
  end;
end;

function TAtlasPathTrace.OnStepLine(const AFileName: string; ALine: Integer): Boolean;
var
  mStep: TAtlasProblemStep;
begin
  for mStep in FProblem.Path do
  begin
    if InFile(mStep, AFileName) and (mStep.Line = ALine) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAtlasPathTrace.SameFinding(const AFileName: string; const AProblem: TAtlasProblem): Boolean;
begin
  Result := FActive and (KeyOf(FFileName, FProblem) = KeyOf(AFileName, AProblem));
end;

procedure TAtlasPathTrace.Open(const AFileName: string; const AProblem: TAtlasProblem; APinned: Boolean);
begin
  FFileName := AFileName;
  FProblem := AProblem;
  FActive := True;
  FStep := 0;
  FPinned := APinned;
  FDismissed := '';
end;

procedure TAtlasPathTrace.Start(const AFileName: string; const AProblem: TAtlasProblem; APinned: Boolean);
begin
  if HasPath(AProblem) then
  begin
    Open(AFileName, AProblem, APinned);
  end;
end;

procedure TAtlasPathTrace.Stop;
begin
  if FActive then
  begin
    FDismissed := KeyOf(FFileName, FProblem);
  end;
  FActive := False;
  FPinned := False;
  FStep := -1;
  FProblem := Default(TAtlasProblem);
end;

function TAtlasPathTrace.CanNext: Boolean;
begin
  Result := FActive and (FStep < High(FProblem.Path));
end;

function TAtlasPathTrace.CanPrevious: Boolean;
begin
  Result := FActive and (FStep > 0);
end;

function TAtlasPathTrace.Next: Boolean;
begin
  Result := CanNext;
  if Result then
  begin
    Inc(FStep);
  end;
end;

function TAtlasPathTrace.Previous: Boolean;
begin
  Result := CanPrevious;
  if Result then
  begin
    Dec(FStep);
  end;
end;

function TAtlasPathTrace.Current: TAtlasProblemStep;
begin
  Result := Default(TAtlasProblemStep);
  if FActive and (FStep >= 0) and (FStep <= High(FProblem.Path)) then
  begin
    Result := FProblem.Path[FStep];
  end;
end;

function TAtlasPathTrace.StepFileName(AIndex: Integer): string;
begin
  Result := '';
  if FActive and (AIndex >= 0) and (AIndex <= High(FProblem.Path)) then
  begin
    Result := FFileName;
    if FProblem.Path[AIndex].Uri <> '' then
    begin
      Result := TLspUris.ToPath(FProblem.Path[AIndex].Uri);
    end;
  end;
end;

function TAtlasPathTrace.Marks(const AFileName: string): TArray<TAtlasPathMark>;
var
  mIndex: Integer;
  mStep: TAtlasProblemStep;
  mMark: TAtlasPathMark;
begin
  Result := nil;
  if not FActive then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FProblem.Path) do
  begin
    mStep := FProblem.Path[mIndex];
    if not InFile(mStep, AFileName) then
    begin
      Continue;
    end;
    mMark.Number := mIndex + 1;
    mMark.Line := mStep.Line;
    mMark.Character := mStep.Character;
    mMark.EndCharacter := mStep.EndCharacter;
    if mStep.EndLine > mStep.Line then
    begin
      mMark.EndCharacter := High(Integer);
    end;
    mMark.Kind := mStep.Kind;
    mMark.Message := mStep.Message;
    mMark.Current := mIndex = FStep;
    Result := Result + [mMark];
  end;
end;

function TAtlasPathTrace.MarksOnLine(const AFileName: string; ALine: Integer): TArray<TAtlasPathMark>;
var
  mMark: TAtlasPathMark;
begin
  Result := nil;
  for mMark in Marks(AFileName) do
  begin
    if mMark.Line = ALine then
    begin
      Result := Result + [mMark];
    end;
  end;
end;

function TAtlasPathTrace.Pick(const AFileName: string; const AAtCaret: TArray<TAtlasProblem>;
  out AHit: TAtlasProblem): Boolean;
var
  mProblem: TAtlasProblem;
begin
  Result := False;
  AHit := Default(TAtlasProblem);
  for mProblem in AAtCaret do
  begin
    // Der gezeigte Befund hat Vorrang vor einem anderen an derselben Stelle.
    if HasPath(mProblem) and (not Result or SameFinding(AFileName, mProblem)) then
    begin
      AHit := mProblem;
      Result := True;
    end;
  end;
end;

function TAtlasPathTrace.FollowShown(const AFileName: string; ALine: Integer; const AHit: TAtlasProblem;
  AFound, AEnabled: Boolean): TAtlasPathFollow;
begin
  Result := TAtlasPathFollow.Unchanged;
  if not AEnabled then
  begin
    Stop;
    FDismissed := '';
    Exit(TAtlasPathFollow.Ended);
  end;
  if (AFound and SameFinding(AFileName, AHit)) or FPinned or OnStepLine(AFileName, ALine) then
  begin
    Exit;
  end;
  if AFound then
  begin
    Open(AFileName, AHit, False);
    Exit(TAtlasPathFollow.Started);
  end;
  Stop;
  FDismissed := '';
  Result := TAtlasPathFollow.Ended;
end;

function TAtlasPathTrace.Follow(const AFileName: string; ALine: Integer; const AAtCaret: TArray<TAtlasProblem>;
  AEnabled: Boolean): TAtlasPathFollow;
var
  mHit: TAtlasProblem;
  mFound: Boolean;
begin
  Result := TAtlasPathFollow.Unchanged;
  mFound := AEnabled and Pick(AFileName, AAtCaret, mHit);
  if not mFound then
  begin
    // Die Schreibmarke hat den Befund verlassen: Ein ausgeblendeter erscheint wieder, sobald sie zurückkehrt.
    FDismissed := '';
  end;
  if FActive then
  begin
    Exit(FollowShown(AFileName, ALine, mHit, mFound, AEnabled));
  end;
  if mFound and (KeyOf(AFileName, mHit) <> FDismissed) then
  begin
    Open(AFileName, mHit, False);
    Result := TAtlasPathFollow.Started;
  end;
end;

end.
