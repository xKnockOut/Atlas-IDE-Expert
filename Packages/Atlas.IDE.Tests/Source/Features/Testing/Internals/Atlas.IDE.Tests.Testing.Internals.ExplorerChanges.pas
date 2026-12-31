/// <summary>Vergleich zum letzten Lauf im Fenster „Atlas-Tests“: Marken, Texte und Kopfzeile mit den Zahlen.</summary>
/// <remarks>
/// Vergleich zum letzten Lauf im Fenster „Atlas-Tests“ (#2404, tests.runChanges):
/// - Marken der Zeilen („neu rot“, „wieder grün“, „geändert“, „neu“) und Texte der Zeile in den Einzelheiten
///   („neu rot, war grün um 11:02“) aus den Texten des Moduls.
/// - Kopfzeile mit den Zahlen je Einteilung und ihren Filtern; ohne Vergleich (erster Lauf, Einstellung aus) gibt es
///   sie nicht.
/// - Zahl der neu roten Tests für die Statusleiste.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.ExplorerChanges;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Contract.Changes,
  Atlas.IDE.Tests.Testing.Contract.Explorer,
  Atlas.IDE.Tests.Testing.Internals.Explorer;

type
  TAtlasIdeExplorerChanges = class
  public
    /// <summary>Marken je Einteilung in ATexts (Zeilentexte der Knoten) eintragen.</summary>
    class procedure FillMarks(var ATexts: TAtlasTestRowTexts); static;
    /// <summary>Kopfzeile von AView aus den Tests in ANodes setzen bzw. ausblenden.</summary>
    class procedure ShowHeader(const AView: IAtlasTestsExplorerView; const ANodes: TArray<TAtlasTestNode>); static;
    /// <summary>Zeile der Einzelheiten zur Einteilung des Tests (bzw. des Tests des Falls) ANode: „Seit dem Lauf
    /// davor: neu rot, war grün um 11:02“; leer ohne Einteilung, ohne Text oder mit tests.runChanges aus.</summary>
    class function DetailLines(const ANode: TAtlasTestNode; const AUnits: TArray<TAtlasTestUnitInput>):
      TArray<TAtlasTestStackLine>; static;
    /// <summary>Tests unter ANodes, die seit dem Lauf davor neu rot sind; 0 mit tests.runChanges aus.</summary>
    class function NewRed(const ANodes: TArray<TAtlasTestNode>): Integer; static;
    /// <summary>Beschreibung je Einteilung („neu rot, war grün um %s“) für Einzelheiten und Testmarke.</summary>
    class function Descriptions: TAtlasTestChangeTexts; static;
  end;

implementation

uses
  System.DateUtils,
  Atlas.IDE.Tests.Testing.Internals.RunChanges,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts;

class procedure TAtlasIdeExplorerChanges.FillMarks(var ATexts: TAtlasTestRowTexts);
begin
  ATexts.Changes[TAtlasTestChange.NewRed] := TAtlasTestsStrings.Text(TAtlasTestsTextId.ChangeMarkNewRed);
  ATexts.Changes[TAtlasTestChange.Fixed] := TAtlasTestsStrings.Text(TAtlasTestsTextId.ChangeMarkFixed);
  ATexts.Changes[TAtlasTestChange.Changed] := TAtlasTestsStrings.Text(TAtlasTestsTextId.ChangeMarkChanged);
  ATexts.Changes[TAtlasTestChange.Added] := TAtlasTestsStrings.Text(TAtlasTestsTextId.ChangeMarkAdded);
end;

class function TAtlasIdeExplorerChanges.Descriptions: TAtlasTestChangeTexts;
begin
  Result[TAtlasTestChange.Added] := TAtlasTestsStrings.Text(TAtlasTestsTextId.ChangeAdded);
  Result[TAtlasTestChange.NewRed] := TAtlasTestsStrings.Text(TAtlasTestsTextId.ChangeNewRed);
  Result[TAtlasTestChange.Fixed] := TAtlasTestsStrings.Text(TAtlasTestsTextId.ChangeFixed);
  Result[TAtlasTestChange.StillRed] := TAtlasTestsStrings.Text(TAtlasTestsTextId.ChangeStillRed);
  Result[TAtlasTestChange.StillGreen] := TAtlasTestsStrings.Text(TAtlasTestsTextId.ChangeStillGreen);
  Result[TAtlasTestChange.Changed] := TAtlasTestsStrings.Text(TAtlasTestsTextId.ChangeChanged);
  // Wackelnde Tests haben ihre eigenen Einzelheiten (Verlauf).
  Result[TAtlasTestChange.Flaky] := '';
end;

class procedure TAtlasIdeExplorerChanges.ShowHeader(const AView: IAtlasTestsExplorerView;
  const ANodes: TArray<TAtlasTestNode>);
var
  mCounts: TAtlasTestChangeCounts;
  mChange: TAtlasTestChange;
  mTotal: Integer;
begin
  mCounts := TAtlasTestExplorer.ChangeCounts(ANodes);
  mTotal := 0;
  for mChange := Low(TAtlasTestChange) to High(TAtlasTestChange) do
  begin
    Inc(mTotal, mCounts[mChange]);
  end;
  AView.SetChanges(mCounts, TAtlasTestingSettings.Current.TestsRunChanges and (mTotal > 0));
end;

class function TAtlasIdeExplorerChanges.DetailLines(const ANode: TAtlasTestNode;
  const AUnits: TArray<TAtlasTestUnitInput>): TArray<TAtlasTestStackLine>;
var
  mEntry: TAtlasTestChangeEntry;
  mText: string;
  mLine: TAtlasTestStackLine;
begin
  Result := nil;
  if not TAtlasTestingSettings.Current.TestsRunChanges or not TAtlasTestExplorer.ChangeOf(ANode, AUnits, mEntry) then
  begin
    Exit;
  end;
  mText := TAtlasTestRunChanges.Line(mEntry, TAtlasTestRunChanges.TimeText(
    TTimeZone.Local.ToLocalTime(mEntry.BeforeUtc), Now), Descriptions);
  if mText <> '' then
  begin
    // Zeile ohne Fundstelle.
    mLine := Default(TAtlasTestStackLine);
    mLine.Text := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.ChangeDetail, [mText]);
    mLine.Line := -1;
    Result := TArray<TAtlasTestStackLine>.Create(mLine);
  end;
end;

class function TAtlasIdeExplorerChanges.NewRed(const ANodes: TArray<TAtlasTestNode>): Integer;
begin
  Result := 0;
  if TAtlasTestingSettings.Current.TestsRunChanges then
  begin
    Result := TAtlasTestExplorer.ChangeCounts(ANodes)[TAtlasTestChange.NewRed];
  end;
end;

end.
