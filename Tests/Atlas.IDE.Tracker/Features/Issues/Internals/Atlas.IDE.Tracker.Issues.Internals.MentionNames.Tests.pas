/// <summary>Tests der Anfrage atlas.server.mentionNames aus dem Plugin (#2139).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.MentionNames.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Argument und Antwort.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasMentionNamesTests = class
  public
    /// <summary>Projekt und alle Namen in einem Argument.</summary>
    [Test]
    procedure ArgumentsCarryNames;
    /// <summary>Units und Symbole landen im Index.</summary>
    [Test]
    procedure AnswerFillsIndex;
    /// <summary>Unvollständiger Index des Servers wird gemeldet.</summary>
    [Test]
    procedure IncompleteAnswerIsReported;
    /// <summary>Unlesbare Antwort: kein Index.</summary>
    [Test]
    procedure BrokenAnswerFails;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.Mentions,
  Atlas.IDE.Tracker.Issues.Internals.MentionNames;

{ TAtlasMentionNamesTests }

procedure TAtlasMentionNamesTests.ArgumentsCarryNames;
begin
  Assert.AreEqual('[{"project":"C:\\P\\Shop.dproj","names":["Shop.Kasse","TKasse.Buchen"]}]',
    TAtlasMentionNames.Arguments('C:\P\Shop.dproj', ['Shop.Kasse', 'TKasse.Buchen']));
end;

procedure TAtlasMentionNamesTests.AnswerFillsIndex;
var
  mIndex: TAtlasMentionIndex;
  mComplete: Boolean;
  mUnitName: string;
  mSymbol: TAtlasMentionSymbol;
begin
  mIndex := TAtlasMentionIndex.Create;
  try
    Assert.IsTrue(TAtlasMentionNames.Read('{"complete":true,"units":[{"name":"Shop.Kasse","file":"C:/P/Shop.Kasse.pas"}],"symbols":[' +
      '{"name":"TLager","unit":"Shop.Lager"},' +
      '{"name":"","unit":"X"},7]}', mIndex, mComplete));
    Assert.IsTrue(mComplete);
    Assert.IsTrue(mIndex.FindUnit('shop.kasse', mUnitName));
    Assert.AreEqual('Shop.Kasse', mUnitName);
    Assert.AreEqual('C:/P/Shop.Kasse.pas', mIndex.FileOf('shop.kasse'));
    Assert.AreEqual('', mIndex.FileOf('Shop.Lager'));
    Assert.IsTrue(mIndex.FindSymbol('tlager', mSymbol));
    Assert.AreEqual('Shop.Lager', mSymbol.UnitName);
    Assert.IsFalse(mIndex.FindSymbol('', mSymbol));
  finally
    mIndex.Free;
  end;
end;

procedure TAtlasMentionNamesTests.IncompleteAnswerIsReported;
var
  mIndex: TAtlasMentionIndex;
  mComplete: Boolean;
begin
  mIndex := TAtlasMentionIndex.Create;
  try
    Assert.IsTrue(TAtlasMentionNames.Read('{"complete":false,"units":[],"symbols":[]}', mIndex, mComplete));
    Assert.IsFalse(mComplete);
  finally
    mIndex.Free;
  end;
end;

procedure TAtlasMentionNamesTests.BrokenAnswerFails;
var
  mIndex: TAtlasMentionIndex;
  mComplete: Boolean;
begin
  mIndex := TAtlasMentionIndex.Create;
  try
    Assert.IsFalse(TAtlasMentionNames.Read('[]', mIndex, mComplete));
    Assert.IsFalse(TAtlasMentionNames.Read('', mIndex, mComplete));
    Assert.IsFalse(TAtlasMentionNames.Read('{"error":"x"}', mIndex, mComplete));
  finally
    mIndex.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMentionNamesTests);

end.
