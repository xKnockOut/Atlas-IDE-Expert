unit Atlas.IDE.Editor.Hover.Hosting.ProbeValue.Tests;

// Prüfpunkt hover.text (Atlas.IDE.Editor.Hover.Hosting.ProbeValue, #3638): Deklaration, Doku, Wert und Befunde in
// der Reihenfolge des Tooltips, leere Teile entfallen, geschlossen heißt „nicht bereit“.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasHoverProbeTests = class
  public
    /// <summary>Deklaration, Doku und Wert stehen je in einer Zeile.</summary>
    [Test]
    procedure ShowsDeclarationDocumentationAndValue;
    /// <summary>Leere Teile ergeben keine leeren Zeilen.</summary>
    [Test]
    procedure SkipsEmptyParts;
    /// <summary>Befunde stehen als „Regel: Meldung“ darunter, Fehler vor Warnungen.</summary>
    [Test]
    procedure ListsProblemsErrorsFirst;
    /// <summary>Ein Tooltip ohne Inhalt ist bereit und leer; geschlossen ist nicht bereit.</summary>
    [Test]
    procedure EmptyViewIsReadyClosedIsNot;
    /// <summary>Show und Hide melden über den gesetzten Weg; danach ohne Weg nichts.</summary>
    [Test]
    procedure ReportsThroughThePublishWay;
    /// <summary>Der Wert aus dem Debugger steht unter dem Wert der Konstante, beide wie im Tooltip.</summary>
    [Test]
    procedure ShowsTheValueOfTheDebugger;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Hosting.View,
  Atlas.IDE.Editor.Hover.Hosting.ProbeValue,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.Plugin.Problems.Contract;

function Problem(ASeverity: TAtlasProblemSeverity; const ACode, AMessage: string): TAtlasProblem;
begin
  Result := Default(TAtlasProblem);
  Result.Severity := ASeverity;
  Result.Code := ACode;
  Result.Message := AMessage;
end;

{ TAtlasHoverProbeTests }

procedure TAtlasHoverProbeTests.ShowsDeclarationDocumentationAndValue;
var
  mData: TAtlasHoverData;
  mValue: TAtlasSelfTestValue;
begin
  mData := Default(TAtlasHoverData);
  mData.Declaration := 'class TWarenkorb';
  mData.Documentation := 'Holds the positions.';
  mData.Value := '42';
  mValue := TAtlasHoverProbe.Shown(TAtlasHoverView.Create(mData));
  Assert.IsTrue(mValue.Ready);
  Assert.IsFalse(mValue.IsList);
  Assert.AreEqual('class TWarenkorb' + #10 + 'Holds the positions.' + #10 + '42', mValue.Text);
end;

procedure TAtlasHoverProbeTests.SkipsEmptyParts;
var
  mData: TAtlasHoverData;
begin
  mData := Default(TAtlasHoverData);
  mData.Declaration := 'procedure Foo';
  Assert.AreEqual('procedure Foo', TAtlasHoverProbe.Shown(TAtlasHoverView.Create(mData)).Text);
end;

procedure TAtlasHoverProbeTests.ListsProblemsErrorsFirst;
var
  mView: TAtlasHoverView;
begin
  mView := TAtlasHoverView.Create(Default(TAtlasHoverData));
  mView.Problems := TArray<TAtlasProblem>.Create(
    Problem(TAtlasProblemSeverity.Warning, 'unused-variable', 'Not used'),
    Problem(TAtlasProblemSeverity.Error, 'E2003', 'Undeclared identifier'));
  Assert.AreEqual('E2003: Undeclared identifier' + #10 + 'unused-variable: Not used',
    TAtlasHoverProbe.Shown(mView).Text);
end;

procedure TAtlasHoverProbeTests.EmptyViewIsReadyClosedIsNot;
var
  mValue: TAtlasSelfTestValue;
begin
  mValue := TAtlasHoverProbe.Shown(TAtlasHoverView.Create(Default(TAtlasHoverData)));
  Assert.IsTrue(mValue.Ready);
  Assert.AreEqual('', mValue.Text);
  Assert.IsFalse(TAtlasHoverProbe.Closed.Ready);
end;

procedure TAtlasHoverProbeTests.ReportsThroughThePublishWay;
var
  mLast: TAtlasSelfTestValue;
  mPublish: TAtlasSelfTestPublish;
  mCalls: Integer;
  mData: TAtlasHoverData;
begin
  mCalls := 0;
  mLast := Default(TAtlasSelfTestValue);
  mData := Default(TAtlasHoverData);
  mData.Declaration := 'class TWarenkorb';
  mPublish :=
    procedure(const AValue: TAtlasSelfTestValue)
    begin
      mLast := AValue;
      Inc(mCalls);
    end;
  TAtlasHoverProbe.Show(mPublish, TAtlasHoverView.Create(mData));
  Assert.AreEqual('class TWarenkorb', mLast.Text);
  TAtlasHoverProbe.Hide(mPublish);
  Assert.IsFalse(mLast.Ready);
  Assert.AreEqual(2, mCalls);
  // Ohne Meldeweg nichts.
  TAtlasHoverProbe.Hide(nil);
  Assert.AreEqual(2, mCalls);
end;

procedure TAtlasHoverProbeTests.ShowsTheValueOfTheDebugger;
var
  mData: TAtlasHoverData;
  mView: TAtlasHoverView;
begin
  mData := Default(TAtlasHoverData);
  mData.Declaration := 'const cMax = 7';
  mData.Value := '7';
  mView := TAtlasHoverView.Create(mData);
  mView.DebugValue := TAtlasDebugValue.Evaluated('cMax', '7');
  Assert.AreEqual('const cMax = 7' + #10 + '7' + #10 + 'cMax = 7', TAtlasHoverProbe.Shown(mView).Text);
end;

end.
