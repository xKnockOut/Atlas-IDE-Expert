/// <summary>Reihenfolge der letzten Testläufe für die Suche nach dem Verursacher, ohne VCL und Windows.</summary>
/// <remarks>
/// Reihenfolge der letzten Testläufe für die Suche nach dem Verursacher (#2400), ohne VCL, Windows und Open Tools API,
/// auch unter FPC prüfbar:
/// - Jeder gemeldete Lauf mit Bericht legt die Namen der Tests in Berichtsreihenfolge ab (ohne übersprungene, die nicht
///   laufen) und welche davon rot waren; je Testprojekt zählen die letzten cMaxRuns Läufe.
/// - Find liefert zum roten Zieltest die Tests vor und nach ihm in dem gemerkten Lauf, in dem er rot war und die
/// meisten
///   Tests vor ihm liefen (bei Gleichstand der jüngste): „Fehlgeschlagene erneut ausführen“ oder ein späterer Lauf nur
///   mit dem Zieltest verdrängen den Gesamtlauf nicht, in dem die Vorgänger standen.
/// Die Reihenfolge im Bericht ist nicht verbürgt die des Laufs (DUnitX schreibt den Bericht fixtureweise); darum nennt
/// Find auch die Tests nach dem Zieltest, mit denen die Suche notfalls verbreitert
/// (Atlas.IDE.Tests.Testing.Internals.Bisect).</remarks>
unit Atlas.IDE.Tests.Testing.Internals.BisectRuns;

interface

uses
  Atlas.Text.TestResults;

type
{$SCOPEDENUMS ON}
  /// <summary>Was ein Lauf über den Zieltest sagt: rot, grün oder nichts (er fehlt im Bericht, wurde übersprungen oder
  /// der Bericht ist ungültig).</summary>
  TAtlasBisectVerdict = (Missing, Green, Red);
{$SCOPEDENUMS OFF}

  /// <summary>Tests vor und nach einem Zieltest in der Reihenfolge des Berichts.</summary>
  TAtlasBisectCandidates = record
    Before: TArray<string>;
    After: TArray<string>;
  end;

  TAtlasTestBisectRuns = class
  public const
    /// <summary>So viele Läufe bleiben gemerkt.</summary>
    cMaxRuns = 5;
  private type
    TRun = record
      Project: string;
      Names: TArray<string>;
      Failed: TArray<string>;
    end;
  private
    FRuns: TArray<TRun>;
    /// <summary>Kommt AName in ANames vor?</summary>
    class function Listed(const ANames: TArray<string>; const AName: string): Boolean; static;
    /// <summary>Der erste Name in ANames, der AName ist oder darunter liegt (Test einer Unit oder Fixture, Fall einer
    /// Methode); '' ohne.</summary>
    class function FirstBelow(const ANames: TArray<string>; const AName: string): string; static;
    /// <summary>Letzter Index von AName in ANames; -1 ohne.</summary>
    class function IndexOfName(const ANames: TArray<string>; const AName: string): Integer; static;
  public
    /// <summary>Lauf ARun des Testprojekts AProject merken; ein Lauf ohne gültigen Bericht oder ohne Tests nicht.
    /// </summary>
    procedure Remember(const AProject: string; const ARun: TTestRunResult);
    /// <summary>Vorgänger und Nachfolger von ATarget in dem gemerkten Lauf von AProject, in dem er rot war und die
    /// meisten Tests vor ihm liefen (bei Gleichstand der jüngste). False ohne solchen Lauf.</summary>
    function Find(const AProject, ATarget: string; out ACandidates: TAtlasBisectCandidates): Boolean;
    /// <summary>Voller Name des ersten roten Tests aus den gemerkten Läufen von AProject, den ANames nennt: Tests,
    /// Methoden mit Fällen, Fixtures oder Units; '' ohne.</summary>
    function FirstFailed(const AProject: string; const ANames: TArray<string>): string;
    /// <summary>Ergebnis von ATarget in ARun: Fehlschlag und Fehler sind rot.</summary>
    class function VerdictOf(const ARun: TTestRunResult; const ATarget: string): TAtlasBisectVerdict; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasTestBisectRuns }

class function TAtlasTestBisectRuns.IndexOfName(const ANames: TArray<string>; const AName: string): Integer;
begin
  Result := High(ANames);
  while (Result >= 0) and (ANames[Result] <> AName) do
  begin
    Dec(Result);
  end;
end;

class function TAtlasTestBisectRuns.Listed(const ANames: TArray<string>; const AName: string): Boolean;
begin
  Result := IndexOfName(ANames, AName) >= 0;
end;

procedure TAtlasTestBisectRuns.Remember(const AProject: string; const ARun: TTestRunResult);
var
  mRun: TRun;
  mCase: TTestCaseResult;
  mOwn: TArray<TRun>;
  mIndex: Integer;
begin
  if not ARun.Valid or (Length(ARun.Cases) = 0) then
  begin
    Exit;
  end;
  mRun := Default(TRun);
  mRun.Project := AProject;
  for mCase in ARun.Cases do
  begin
    if mCase.Outcome <> TTestOutcome.Skipped then
    begin
      mRun.Names := mRun.Names + [mCase.FullName];
    end;
    if mCase.IsFailure then
    begin
      mRun.Failed := mRun.Failed + [mCase.FullName];
    end;
  end;
  FRuns := FRuns + [mRun];
  // Je Testprojekt die letzten Läufe behalten.
  mOwn := nil;
  for mIndex := High(FRuns) downto 0 do
  begin
    if not SameText(FRuns[mIndex].Project, AProject) or (Length(mOwn) < cMaxRuns) then
    begin
      mOwn := TArray<TRun>.Create(FRuns[mIndex]) + mOwn;
    end;
  end;
  FRuns := mOwn;
end;

function TAtlasTestBisectRuns.Find(const AProject, ATarget: string; out ACandidates: TAtlasBisectCandidates): Boolean;
var
  mIndex, mAt: Integer;
begin
  ACandidates := Default(TAtlasBisectCandidates);
  Result := False;
  for mIndex := High(FRuns) downto 0 do
  begin
    if not SameText(FRuns[mIndex].Project, AProject) or not Listed(FRuns[mIndex].Failed, ATarget) then
    begin
      Continue;
    end;
    mAt := IndexOfName(FRuns[mIndex].Names, ATarget);
    // Von neu nach alt: nur ein Lauf mit mehr Vorgängern löst den jüngeren ab.
    if (mAt >= 0) and (not Result or (mAt > Length(ACandidates.Before))) then
    begin
      ACandidates.Before := Copy(FRuns[mIndex].Names, 0, mAt);
      ACandidates.After := Copy(FRuns[mIndex].Names, mAt + 1, Length(FRuns[mIndex].Names));
      Result := True;
    end;
  end;
end;

class function TAtlasTestBisectRuns.FirstBelow(const ANames: TArray<string>; const AName: string): string;
var
  mName: string;
begin
  Result := '';
  for mName in ANames do
  begin
    // Benannte Fälle heißen „Methode.Fall“, Fälle ohne eigenen Namen „Methode(1,2)“.
    if (mName = AName) or mName.StartsWith(AName + '.') or mName.StartsWith(AName + '(') then
    begin
      Exit(mName);
    end;
  end;
end;

function TAtlasTestBisectRuns.FirstFailed(const AProject: string; const ANames: TArray<string>): string;
var
  mName: string;
  mIndex: Integer;
begin
  Result := '';
  for mName in ANames do
  begin
    for mIndex := High(FRuns) downto 0 do
    begin
      if SameText(FRuns[mIndex].Project, AProject) then
      begin
        Result := FirstBelow(FRuns[mIndex].Failed, mName);
      end;
      if Result <> '' then
      begin
        Exit;
      end;
    end;
  end;
end;

class function TAtlasTestBisectRuns.VerdictOf(const ARun: TTestRunResult; const ATarget: string): TAtlasBisectVerdict;
var
  mCase: TTestCaseResult;
begin
  Result := TAtlasBisectVerdict.Missing;
  if not ARun.Valid then
  begin
    Exit;
  end;
  for mCase in ARun.Cases do
  begin
    if (mCase.FullName = ATarget) and (mCase.Outcome <> TTestOutcome.Skipped) then
    begin
      // Mit mehreren Fällen unter einem Namen genügt ein roter.
      if mCase.IsFailure then
      begin
        Result := TAtlasBisectVerdict.Red;
        Exit;
      end;
      Result := TAtlasBisectVerdict.Green;
    end;
  end;
end;

end.
