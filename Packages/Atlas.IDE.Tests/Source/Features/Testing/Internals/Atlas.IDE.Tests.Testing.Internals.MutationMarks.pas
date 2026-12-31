/// <summary>Ergebnisse des Mutationslaufs als Marken der gemeinsamen Rinne mit Tooltip je Zeile.</summary>
/// <remarks>
/// Ergebnisse des Mutationslaufs (#1460) als Marken der gemeinsamen Rinne (IAtlasTestsMarks; die Shell zeichnet
/// sie):
/// - je Zeile mit Mutanten eine Marke: gut, wenn alle erkannt wurden (auch
///   durch Zeitüberschreitung), schlecht, wenn einer überlebt hat oder keinen
///   Test hat, der ihn erreicht (#2399), neutral, wenn keiner bewertbar war
///   (nicht übersetzbar, nicht anwendbar);
/// - Tooltip: Zahlen der Zeile, je Mutant Original, Ersatz und Ausgang (mit
///   dem erkennenden Test) und die Zeit des Laufs;
/// - nur Routinen, deren Text seit dem Lauf gleich geblieben ist
///   (TAtlasMutationResults.MarksOf); wer eine Routine ändert, sieht ihre
///   Punkte nicht mehr, bis sie neu geprüft ist.
/// Die Ergebnisse hält TAtlasIdeMutationRun.Current; abschaltbar über
/// tests.mutation (Lauf) und tests.mutation.marks (Anzeige). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.MutationMarks;

interface

uses
  Atlas.IDE.Tests.Testing.Contract.Marks,
  Atlas.IDE.Tests.Testing.Internals.MutationResults;

type
  TAtlasTestsMutationMarks = class(TInterfacedObject, IAtlasTestsMarks)
  private
    /// <summary>Datei und Zeilen der letzten Verankerung und die Marken dazu.</summary>
    FFileName: string;
    FLines: TArray<string>;
    FMarks: TArray<TAtlasMutationLineMark>;
    /// <summary>Stand der Ergebnisse, zu dem FMarks gehört.</summary>
    FVersion: Integer;
    /// <summary>Marken der verankerten Datei aus den aktuellen Ergebnissen neu bilden.</summary>
    procedure Refresh;
    /// <summary>Marke an ALine in AFileName; False ohne.</summary>
    function MarkOf(const AFileName: string; ALine: Integer; out AMark: TAtlasMutationLineMark): Boolean;
  public
    /// <inheritdoc/>
    function Wanted: Boolean;
    /// <inheritdoc/>
    procedure Track(const AFileName, AText: string; AOpened: Boolean);
    /// <inheritdoc/>
    function HasMarks(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function MarkAt(const AFileName: string; ALine: Integer; out ATone: TAtlasTestMarkTone): Boolean;
    /// <inheritdoc/>
    function TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.IDE.Tests.Testing.Internals.MutationRun,
  Atlas.IDE.Tests.Testing.Internals.MutationReachTexts,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts;

{ TAtlasTestsMutationMarks }

function TAtlasTestsMutationMarks.Wanted: Boolean;
begin
  Result := TAtlasTestingSettings.Current.TestsMutation and TAtlasTestingSettings.Current.TestsMutationMarks and
    (TAtlasIdeMutationRun.Current <> nil);
end;

procedure TAtlasTestsMutationMarks.Track(const AFileName, AText: string; AOpened: Boolean);
begin
  FFileName := AFileName;
  FLines := TTextLines.SplitLines(AText);
  Refresh;
end;

function TAtlasTestsMutationMarks.HasMarks(const AFileName: string): Boolean;
begin
  if not TPathKeys.Same(AFileName, FFileName) or (TAtlasIdeMutationRun.Current = nil) then
  begin
    Exit(False);
  end;
  // Neue Ergebnisse seit der Verankerung: aus den gemerkten Zeilen, ohne die IDE zu fragen.
  if FVersion <> TAtlasIdeMutationRun.Current.Version then
  begin
    Refresh;
  end;
  Result := Length(FMarks) > 0;
end;

function TAtlasTestsMutationMarks.MarkAt(const AFileName: string; ALine: Integer;
  out ATone: TAtlasTestMarkTone): Boolean;
var
  mMark: TAtlasMutationLineMark;
begin
  ATone := TAtlasTestMarkTone.Neutral;
  Result := MarkOf(AFileName, ALine, mMark);
  if mMark.AnySurvived or mMark.AnyUncovered then
  begin
    ATone := TAtlasTestMarkTone.Bad;
  end
  else if mMark.AnyKilled then
  begin
    ATone := TAtlasTestMarkTone.Good;
  end;
end;

function TAtlasTestsMutationMarks.TipText(const AFileName: string; ALine: Integer;
  out ATitle, AText: string): Boolean;
var
  mMark: TAtlasMutationLineMark;
  mTotals: TAtlasMutationTotals;
  mLines: TArray<string>;
  mIndex: Integer;
begin
  ATitle := '';
  AText := '';
  Result := MarkOf(AFileName, ALine, mMark);
  if not Result then
  begin
    Exit;
  end;
  mTotals := Default(TAtlasMutationTotals);
  SetLength(mLines, Length(mMark.Outcomes));
  for mIndex := 0 to High(mMark.Outcomes) do
  begin
    mTotals.Add(mMark.Outcomes[mIndex].Status);
    mLines[mIndex] := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationTipLine, [mMark.Outcomes[mIndex].Original,
      mMark.Outcomes[mIndex].Replacement, TAtlasIdeMutationRun.StatusText(mMark.Outcomes[mIndex].Status,
      mMark.Outcomes[mIndex].By)]);
  end;
  AText := string.Join(#10, mLines);
  ATitle := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.MutationTipTitle, [mTotals.Killed + mTotals.TimedOut,
    mTotals.Survived]);
  if mTotals.NoCoverage > 0 then
  begin
    ATitle := TAtlasMutationReachStrings.Fmt(TAtlasMutationReachTextId.TipTitleUncovered,
      [mTotals.Killed + mTotals.TimedOut, mTotals.Survived, mTotals.NoCoverage]);
  end;
end;

procedure TAtlasTestsMutationMarks.Refresh;
begin
  FMarks := nil;
  if TAtlasIdeMutationRun.Current = nil then
  begin
    Exit;
  end;
  FMarks := TAtlasIdeMutationRun.Current.MarksOf(FFileName, FLines);
  FVersion := TAtlasIdeMutationRun.Current.Version;
end;

function TAtlasTestsMutationMarks.MarkOf(const AFileName: string; ALine: Integer;
  out AMark: TAtlasMutationLineMark): Boolean;
var
  mMark: TAtlasMutationLineMark;
begin
  AMark := Default(TAtlasMutationLineMark);
  if not HasMarks(AFileName) then
  begin
    Exit(False);
  end;
  for mMark in FMarks do
  begin
    if mMark.Line = ALine then
    begin
      AMark := mMark;
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
