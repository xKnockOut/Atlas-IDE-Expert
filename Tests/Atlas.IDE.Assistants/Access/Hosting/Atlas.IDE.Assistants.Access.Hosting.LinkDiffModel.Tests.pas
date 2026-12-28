unit Atlas.IDE.Assistants.Access.Hosting.LinkDiffModel.Tests;

// Vergleich eines Vorschlags der Assistenten-Kopplung ohne Fenster (#2377, #3990): Titel und Zeilen des
// Unterschieds, Hinweis ohne Unterschied, und dass eine Entscheidung nur einmal gilt, bis die Kopplung sie wieder
// freigibt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasLinkDiffModelTests = class
  public
    [Test]
    procedure TitleNamesOnlyTheFile;
    [Test]
    procedure LinesShowTheChange;
    [Test]
    procedure LineEndsDoNotCount;
    [Test]
    procedure SameTextGivesAHint;
    [Test]
    procedure DecidesOnlyOnce;
    [Test]
    procedure ReopenAllowsANewDecision;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Assistants.Access.Hosting.Texts,
  Atlas.IDE.Assistants.Access.Hosting.LinkDiffModel;

/// <summary>Zeile von ALines, die genau AText ist; -1 ohne.</summary>
function IndexOf(const ALines: TArray<string>; const AText: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ALines) do
  begin
    if ALines[mIndex] = AText then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

{ TAtlasLinkDiffModelTests }

procedure TAtlasLinkDiffModelTests.TitleNamesOnlyTheFile;
begin
  Assert.AreEqual('Unit1.pas', TAtlasLinkDiffModel.FileTitle('C:\P\Source\Unit1.pas'));
  Assert.AreEqual(TAtlasAssistantsViewStrings.Fmt(TAtlasAssistantsViewTextId.LinkDiffTitle, ['Unit1.pas']),
    TAtlasLinkDiffModel.Caption('C:\P\Source\Unit1.pas'));
end;

procedure TAtlasLinkDiffModelTests.LinesShowTheChange;
var
  mLines: TArray<string>;
begin
  mLines := TAtlasLinkDiffModel.Lines('Unit1.pas', 'a'#13#10'b'#13#10'c'#13#10, 'a'#13#10'B'#13#10'c'#13#10);
  Assert.IsTrue(Length(mLines) > 2, 'Kopf und Abschnitt');
  Assert.IsTrue(IndexOf(mLines, '-b') >= 0, 'alte Zeile fehlt');
  Assert.IsTrue(IndexOf(mLines, '+B') >= 0, 'neue Zeile fehlt');
  Assert.IsTrue(IndexOf(mLines, '-b') < IndexOf(mLines, '+B'), 'alt vor neu');
  Assert.IsTrue(Pos('Unit1.pas', mLines[0]) > 0, 'Kopf nennt die Datei');
end;

procedure TAtlasLinkDiffModelTests.LineEndsDoNotCount;
var
  mLines: TArray<string>;
begin
  // Der Editor liefert CRLF, der Assistent oft LF: das ist kein Unterschied.
  mLines := TAtlasLinkDiffModel.Lines('Unit1.pas', 'a'#13#10'b'#13#10, 'a'#10'b'#10);
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.AreEqual(TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LinkDiffSame), mLines[0]);
end;

procedure TAtlasLinkDiffModelTests.SameTextGivesAHint;
var
  mLines: TArray<string>;
begin
  mLines := TAtlasLinkDiffModel.Lines('Unit1.pas', 'a'#10'b'#10, 'a'#10'b'#10);
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.AreEqual(TAtlasAssistantsViewStrings.Text(TAtlasAssistantsViewTextId.LinkDiffSame), mLines[0]);
end;

procedure TAtlasLinkDiffModelTests.DecidesOnlyOnce;
var
  mGate: TAtlasLinkDecisionGate;
begin
  mGate := Default(TAtlasLinkDecisionGate);
  Assert.IsFalse(mGate.Decided);
  Assert.IsTrue(mGate.TryDecide, 'erste Entscheidung gilt');
  Assert.IsTrue(mGate.Decided);
  // Schließen nach „Annehmen“ darf nicht noch einmal (als Ablehnen) melden.
  Assert.IsFalse(mGate.TryDecide, 'zweite Entscheidung');
  Assert.IsTrue(mGate.Decided);
end;

procedure TAtlasLinkDiffModelTests.ReopenAllowsANewDecision;
var
  mGate: TAtlasLinkDecisionGate;
begin
  mGate := Default(TAtlasLinkDecisionGate);
  mGate.TryDecide;
  mGate.Reopen;
  Assert.IsFalse(mGate.Decided);
  Assert.IsTrue(mGate.TryDecide);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLinkDiffModelTests);

end.
