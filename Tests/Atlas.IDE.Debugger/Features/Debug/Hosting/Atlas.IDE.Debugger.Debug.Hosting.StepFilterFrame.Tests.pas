unit Atlas.IDE.Debugger.Debug.Hosting.StepFilterFrame.Tests;

// Fenster „Schrittfilter“ (#850), Oberfläche: Grund eines Urteils, Treffer an
// Arten und Mustern erst nach dem Zählen, Zusammenfassung und Sitzungszeile,
// Muster hinzufügen, ersetzen und entfernen (ungültige und doppelte nicht),
// Schalter und Arten melden den ganzen Stand, SetOptions meldet nichts und baut
// die Liste nur bei neuen Mustern neu.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugStepFilterFrameTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure VerdictTexts;
    [Test]
    procedure HitsOnlyWhenCounted;
    [Test]
    procedure SummaryAndSession;
    [Test]
    procedure AddReplaceRemovePatterns;
    [Test]
    procedure ChecksReportWholeState;
    [Test]
    procedure SetOptionsKeepsListWhenUnchanged;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.SteppingTexts,
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Atlas.Text.StepFilter,
  Atlas.IDE.Debugger.Debug.Internals.StepFilter,
  Atlas.IDE.Debugger.Debug.Hosting.StepFilterFrame,
  Atlas.IDE.Debugger.Debug.Contract.StepFilter,
  Atlas.Tests.DebugLogic;

type
  TChangeLog = class
  public
    Count: Integer;
    Enabled: Boolean;
    Kinds: TStepFilterKinds;
    Patterns: TArray<string>;
  end;

function Counted: TAtlasStepCounts;
begin
  Result := Default(TAtlasStepCounts);
  Result.Files := 12;
  Result.Routines := 340;
  Result.Kinds[TStepFilterKind.Getters] := 41;
  Result.Kinds[TStepFilterKind.Trivial] := 17;
  Result.Patterns := TArray<Integer>.Create(3, 0);
end;

function Watch(ALog: TChangeLog): TAtlasStepFilterChange;
begin
  Result :=
    procedure(AEnabled: Boolean; AKinds: TStepFilterKinds; const APatterns: TArray<string>)
    begin
      Inc(ALog.Count);
      ALog.Enabled := AEnabled;
      ALog.Kinds := AKinds;
      ALog.Patterns := Copy(APatterns);
    end;
end;

{ TAtlasDebugStepFilterFrameTests }

procedure TAtlasDebugStepFilterFrameTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasDebugStepFilterFrameTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasDebugStepFilterFrameTests.VerdictTexts;
var
  mVerdict: TAtlasStepVerdict;
begin
  mVerdict := Default(TAtlasStepVerdict);
  Assert.AreEqual('', TAtlasStepFilterTexts.VerdictText(mVerdict));
  mVerdict.Kind := TAtlasStepVerdictKind.Kind;
  mVerdict.FilterKind := TStepFilterKind.Getters;
  Assert.AreEqual('Getter von Eigenschaften (eine Anweisung)', TAtlasStepFilterTexts.VerdictText(mVerdict));
  mVerdict.Kind := TAtlasStepVerdictKind.Pattern;
  mVerdict.Pattern := '*.Log*';
  Assert.AreEqual('Muster *.Log*', TAtlasStepFilterTexts.VerdictText(mVerdict));
end;

procedure TAtlasDebugStepFilterFrameTests.HitsOnlyWhenCounted;
var
  mCounts: TAtlasStepCounts;
begin
  mCounts := Counted;
  Assert.AreEqual('Getter von Eigenschaften (eine Anweisung)',
    TAtlasStepFilterTexts.KindCaption(TStepFilterKind.Getters, TAtlasStepCountsState.Counting, mCounts));
  Assert.AreEqual('Getter von Eigenschaften (eine Anweisung) – 41',
    TAtlasStepFilterTexts.KindCaption(TStepFilterKind.Getters, TAtlasStepCountsState.Ready, mCounts));
  Assert.AreEqual('3', TAtlasStepFilterTexts.PatternHits(0, TAtlasStepCountsState.Ready, mCounts));
  Assert.AreEqual('0', TAtlasStepFilterTexts.PatternHits(1, TAtlasStepCountsState.Ready, mCounts));
  Assert.AreEqual('', TAtlasStepFilterTexts.PatternHits(2, TAtlasStepCountsState.Ready, mCounts),
    'neues Muster, noch nicht gezählt');
  Assert.AreEqual('', TAtlasStepFilterTexts.PatternHits(0, TAtlasStepCountsState.Unavailable, mCounts));
end;

procedure TAtlasDebugStepFilterFrameTests.SummaryAndSession;
var
  mCounts: TAtlasStepCounts;
begin
  mCounts := Counted;
  Assert.AreEqual('340 Routinen in 12 Dateien des Projekts',
    TAtlasStepFilterTexts.SummaryText(TAtlasStepCountsState.Ready, mCounts));
  mCounts.Truncated := True;
  Assert.AreEqual('340 Routinen in 12 Dateien des Projekts (nur die ersten 12 Dateien)',
    TAtlasStepFilterTexts.SummaryText(TAtlasStepCountsState.Ready, mCounts));
  Assert.AreEqual('Zähle im Index …', TAtlasStepFilterTexts.SummaryText(TAtlasStepCountsState.Counting,
    mCounts));
  Assert.AreEqual('Treffer gibt es erst mit laufendem Server.',
    TAtlasStepFilterTexts.SummaryText(TAtlasStepCountsState.Unavailable, mCounts));
  Assert.AreEqual('', TAtlasStepFilterTexts.SummaryText(TAtlasStepCountsState.None, mCounts));
  Assert.AreEqual('In dieser Debug-Sitzung übersprungen: 0',
    TAtlasStepFilterTexts.SessionText(True, 0, '', ''));
  Assert.AreEqual('In dieser Debug-Sitzung übersprungen: 3 · zuletzt Kunden.TKunde.GetName (Muster *.Get*)',
    TAtlasStepFilterTexts.SessionText(True, 3, 'Kunden.TKunde.GetName', 'Muster *.Get*'));
  Assert.AreEqual(TAtlasSteppingStrings.Text(TAtlasSteppingTextId.StepFilterInactive),
    TAtlasStepFilterTexts.SessionText(False, 3, 'Kunden.TKunde.GetName', 'Muster *.Get*'));
  mCounts.Patterns := nil;
end;

procedure TAtlasDebugStepFilterFrameTests.AddReplaceRemovePatterns;
var
  mHost: TForm;
  mFrame: TAtlasDebugStepFilterFrame;
  mLog: TChangeLog;
begin
  mLog := TChangeLog.Create;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasDebugStepFilterFrame.Create(mHost);
    mFrame.Debug := TestDebugLogic;
    mFrame.Parent := mHost;
    mFrame.HandleNeeded;
    mFrame.SetOptions(True, [TStepFilterKind.Getters], TArray<string>.Create('*.Log*'));
    mFrame.Hooks.Change := Watch(mLog);
    Assert.AreEqual(1, Integer(mFrame.Patterns.List.Items.Count));

    mFrame.Patterns.Edit.Text := '  TBasisForm.*  ';
    Assert.IsTrue(mFrame.Patterns.AddButtonControl.Enabled);
    Assert.IsTrue(mFrame.Patterns.AddPattern);
    Assert.AreEqual(1, Integer(mLog.Count));
    Assert.AreEqual('*.Log*;TBasisForm.*', TStepFilterNames.PatternsText(mLog.Patterns));
    Assert.AreEqual('', mFrame.Patterns.Edit.Text, 'Feld leer für das nächste');
    Assert.AreEqual(2, Integer(mFrame.Patterns.List.Items.Count));

    mFrame.Patterns.Edit.Text := '*.log*';
    Assert.IsFalse(mFrame.Patterns.AddButtonControl.Enabled, 'doppelt ohne Groß-/Kleinschreibung');
    Assert.IsFalse(mFrame.Patterns.AddPattern);
    mFrame.Patterns.Edit.Text := 'a b';
    Assert.IsFalse(mFrame.Patterns.AddPattern, 'Leerraum ist ungültig');
    Assert.AreEqual(1, Integer(mLog.Count));

    Assert.IsFalse(mFrame.Patterns.ReplacePattern(1, '*.Log*'), 'würde doppelt');
    Assert.IsFalse(mFrame.Patterns.ReplacePattern(1, '*.'), 'nur Platzhalter');
    Assert.IsTrue(mFrame.Patterns.ReplacePattern(1, ' Fremd.* '));
    Assert.AreEqual(2, Integer(mLog.Count));
    Assert.AreEqual('*.Log*;Fremd.*', TStepFilterNames.PatternsText(mLog.Patterns));

    Assert.IsFalse(mFrame.Patterns.RemoveSelected, 'ohne Auswahl');
    mFrame.Patterns.List.Items[0].Selected := True;
    Assert.IsTrue(mFrame.Patterns.RemoveButtonControl.Enabled);
    Assert.IsTrue(mFrame.Patterns.RemoveSelected);
    Assert.AreEqual(3, Integer(mLog.Count));
    Assert.AreEqual('Fremd.*', TStepFilterNames.PatternsText(mLog.Patterns));
    Assert.AreEqual(1, Integer(mFrame.Patterns.List.Items.Count));
    Assert.IsTrue(mFrame.Patterns.List.Items[0].Selected, 'Auswahl bleibt an der Stelle');
    Assert.IsTrue(mLog.Enabled);
    Assert.AreEqual<TStepFilterKinds>([TStepFilterKind.Getters], mLog.Kinds);
  finally
    mHost.Free;
    mLog.Patterns := nil;
    mLog.Free;
  end;
end;

procedure TAtlasDebugStepFilterFrameTests.ChecksReportWholeState;
var
  mHost: TForm;
  mFrame: TAtlasDebugStepFilterFrame;
  mLog: TChangeLog;
begin
  mLog := TChangeLog.Create;
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasDebugStepFilterFrame.Create(mHost);
    mFrame.Debug := TestDebugLogic;
    mFrame.Parent := mHost;
    mFrame.HandleNeeded;
    mFrame.Hooks.Change := Watch(mLog);
    mFrame.SetOptions(False, [TStepFilterKind.Trivial], TArray<string>.Create('*.Log*'));
    Assert.AreEqual(0, Integer(mLog.Count), 'SetOptions meldet nichts');
    mFrame.EnabledCheck.Checked := True;
    Assert.AreEqual(1, Integer(mLog.Count));
    Assert.IsTrue(mLog.Enabled);
    Assert.AreEqual<TStepFilterKinds>([TStepFilterKind.Trivial], mLog.Kinds);
    Assert.AreEqual('*.Log*', TStepFilterNames.PatternsText(mLog.Patterns));
  finally
    mHost.Free;
    mLog.Patterns := nil;
    mLog.Free;
  end;
end;

procedure TAtlasDebugStepFilterFrameTests.SetOptionsKeepsListWhenUnchanged;
var
  mHost: TForm;
  mFrame: TAtlasDebugStepFilterFrame;
begin
  mHost := TForm.CreateNew(nil);
  try
    mFrame := TAtlasDebugStepFilterFrame.Create(mHost);
    mFrame.Debug := TestDebugLogic;
    mFrame.Parent := mHost;
    mFrame.HandleNeeded;
    mFrame.SetOptions(True, [], TArray<string>.Create('A.*', 'B.*'));
    mFrame.Patterns.List.Items[1].Selected := True;
    mFrame.SetOptions(False, [TStepFilterKind.Setters], TArray<string>.Create('A.*', 'B.*'));
    Assert.IsTrue(mFrame.Patterns.List.Items[1].Selected, 'gleiche Muster: Liste bleibt samt Auswahl');
    mFrame.SetCounts(Counted);
    Assert.AreEqual('3', mFrame.Patterns.List.Items[0].SubItems[0]);
    Assert.AreEqual(TAtlasStepCountsState.Ready, mFrame.CountsState);
    mFrame.SetOptions(False, [], TArray<string>.Create('C.*'));
    Assert.AreEqual(1, Integer(mFrame.Patterns.List.Items.Count));
    Assert.AreEqual('C.*', mFrame.Patterns.List.Items[0].Caption);
    mFrame.SetNoCounts;
    Assert.AreEqual('', mFrame.Patterns.List.Items[0].SubItems[0]);
  finally
    mHost.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugStepFilterFrameTests);

end.
