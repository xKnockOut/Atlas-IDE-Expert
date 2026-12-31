unit Atlas.IDE.Base.Peek.Hosting.Counterpart.Tests;

// Tests für das Gegenstück neben dem Editor (#2564): Zuordnung über die Gliederung und Entprellung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCounterpartTests = class
  public
    [Test]
    procedure DeclarationShowsBody;
    [Test]
    procedure BodyShowsDeclarationWithDocComment;
    [Test]
    procedure OverloadsAreMatched;
    [Test]
    procedure LocalRoutineBelongsToOuterMethod;
    [Test]
    procedure AbstractAndInterfaceMethodsHaveNoBody;
    [Test]
    procedure ImplementationOnlyRoutineHasNoDeclaration;
    [Test]
    procedure OutsideRoutineIsNone;
    [Test]
    procedure FollowWaitsAndFiresOnce;
    [Test]
    procedure FollowIgnoresEmptyAndRestartsOnChange;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Outline.Model,
  Atlas.Plugin.Outline.TestSupport,
  Atlas.IDE.Base.Peek.Hosting.Model,
  Atlas.IDE.Base.Peek.Hosting.Counterpart;

const
  cLines: array[0..44] of string = (
    'unit U;',                                           // 0
    'interface',                                         // 1
    'type',                                              // 2
    '  IRun = interface',                                // 3
    '    procedure Go;',                                 // 4
    '  end;',                                            // 5
    '  TRun = class',                                    // 6
    '  public',                                          // 7
    '    /// <summary>Startet den Lauf.</summary>',      // 8
    '    procedure Start(const AFilter: string);',       // 9
    '    procedure Add(A: Integer); overload;',          // 10
    '    procedure Add(const A: string); overload;',     // 11
    '    procedure Stop; virtual; abstract;',            // 12
    '  end;',                                            // 13
    '',                                                  // 14
    'implementation',                                    // 15
    '',                                                  // 16
    'procedure Helper;',                                 // 17
    'begin',                                             // 18
    'end;',                                              // 19
    '',                                                  // 20
    'procedure TRun.Start(const AFilter: string);',      // 21
    '',                                                  // 22
    '  procedure Inner;',                                // 23
    '  begin',                                           // 24
    '  end;',                                            // 25
    '',                                                  // 26
    'begin',                                             // 27
    '  Inner;',                                          // 28
    'end;',                                              // 29
    '',                                                  // 30
    'procedure TRun.Add(A: Integer);',                   // 31
    'begin',                                             // 32
    '  Helper;',                                         // 33
    'end;',                                              // 34
    '',                                                  // 35
    'procedure TRun.Add(const A: string);',              // 36
    'begin',                                             // 37
    '  if A = '''' then',                                // 38
    '  begin',                                           // 39
    '    Exit;',                                         // 40
    '  end;',                                            // 41
    'end;',                                              // 42
    '',                                                  // 43
    'end.');                                             // 44

  cFile = 'C:\P\U.pas';

function Lines: TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(cLines));
  for mIndex := 0 to High(cLines) do
  begin
    Result[mIndex] := cLines[mIndex];
  end;
end;

function Nodes: TAtlasOutlineNodes;
begin
  Result := TOutlineTest.NodesOf(string.Join(#13#10, Lines));
end;

function ContentAt(ALine, ACharacter: Integer): TAtlasCounterpartContent;
var
  mNodes: TAtlasOutlineNodes;
begin
  mNodes := Nodes;
  Result := TAtlasCounterpart.Content(TAtlasCounterpart.SpotAt(mNodes, ALine, ACharacter), mNodes, cFile, Lines, 2);
end;

/// <summary>Zeilennummern (0-basiert) der Zeilen, mit Komma getrennt.</summary>
function LinesOf(const ARows: TArray<TAtlasPeekRow>): string;
var
  mRow: TAtlasPeekRow;
begin
  Result := '';
  for mRow in ARows do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + IntToStr(mRow.Line);
  end;
end;

{ TAtlasCounterpartTests }

procedure TAtlasCounterpartTests.DeclarationShowsBody;
var
  mContent: TAtlasCounterpartContent;
begin
  mContent := ContentAt(9, 16);
  Assert.AreEqual(Ord(TAtlasCounterpartKind.Code), Ord(mContent.Kind));
  Assert.AreEqual(Ord(TAtlasCounterpartSide.Body), Ord(mContent.Shows));
  Assert.AreEqual('Start', mContent.Name);
  Assert.AreEqual('21,22,23,24,25,26,27,28,29', LinesOf(mContent.Rows));
  Assert.AreEqual(21, mContent.Place.Line);
  Assert.IsTrue(mContent.Rows[0].Target);
  Assert.AreEqual('Start', Copy(mContent.Rows[0].Text, mContent.Rows[0].NameStart + 1,
    mContent.Rows[0].NameStop - mContent.Rows[0].NameStart));
end;

procedure TAtlasCounterpartTests.BodyShowsDeclarationWithDocComment;
var
  mContent: TAtlasCounterpartContent;
begin
  mContent := ContentAt(28, 3);
  Assert.AreEqual(Ord(TAtlasCounterpartSide.Declaration), Ord(mContent.Shows));
  Assert.AreEqual('8,9', LinesOf(mContent.Rows));
  Assert.AreEqual(9, mContent.Place.Line);
  Assert.IsFalse(mContent.Rows[0].Target);
  Assert.IsTrue(mContent.Rows[1].Target);
end;

procedure TAtlasCounterpartTests.OverloadsAreMatched;
begin
  Assert.AreEqual('36,37,38,39,40,41,42', LinesOf(ContentAt(11, 15).Rows));
  Assert.AreEqual('31,32,33,34', LinesOf(ContentAt(10, 15).Rows));
  Assert.AreEqual('11', LinesOf(ContentAt(40, 4).Rows));
  Assert.AreEqual('10', LinesOf(ContentAt(33, 2).Rows));
end;

procedure TAtlasCounterpartTests.LocalRoutineBelongsToOuterMethod;
var
  mNodes: TAtlasOutlineNodes;
  mInner, mOuter: TAtlasCounterpartSpot;
begin
  mNodes := Nodes;
  mInner := TAtlasCounterpart.SpotAt(mNodes, 24, 3);
  mOuter := TAtlasCounterpart.SpotAt(mNodes, 28, 3);
  Assert.AreEqual(mOuter.Key, mInner.Key);
  Assert.AreEqual('8,9', LinesOf(TAtlasCounterpart.Content(mInner, mNodes, cFile, Lines, 2).Rows));
end;

procedure TAtlasCounterpartTests.AbstractAndInterfaceMethodsHaveNoBody;
var
  mContent: TAtlasCounterpartContent;
begin
  mContent := ContentAt(12, 15);
  Assert.AreEqual(Ord(TAtlasCounterpartKind.NoBody), Ord(mContent.Kind));
  Assert.AreEqual('Stop', mContent.Name);
  Assert.AreEqual(0, Integer(Length(mContent.Rows)));
  Assert.AreEqual(Ord(TAtlasCounterpartKind.NoBody), Ord(ContentAt(4, 15).Kind));
end;

procedure TAtlasCounterpartTests.ImplementationOnlyRoutineHasNoDeclaration;
var
  mContent: TAtlasCounterpartContent;
begin
  mContent := ContentAt(18, 2);
  Assert.AreEqual(Ord(TAtlasCounterpartKind.NoDeclaration), Ord(mContent.Kind));
  Assert.AreEqual(Ord(TAtlasCounterpartSide.Declaration), Ord(mContent.Shows));
  Assert.AreEqual('Helper', mContent.Name);
end;

procedure TAtlasCounterpartTests.OutsideRoutineIsNone;
var
  mNodes: TAtlasOutlineNodes;
begin
  mNodes := Nodes;
  Assert.AreEqual(Ord(TAtlasCounterpartSide.None), Ord(TAtlasCounterpart.SpotAt(mNodes, 7, 3).Side));
  Assert.AreEqual(Ord(TAtlasCounterpartSide.None), Ord(TAtlasCounterpart.SpotAt(mNodes, 16, 0).Side));
  Assert.AreEqual('', TAtlasCounterpart.SpotAt(mNodes, 16, 0).Key);
end;

procedure TAtlasCounterpartTests.FollowWaitsAndFiresOnce;
var
  mFollow: TAtlasCounterpartFollow;
begin
  mFollow := Default(TAtlasCounterpartFollow);
  Assert.IsFalse(mFollow.Due('a', 1000));
  Assert.IsFalse(mFollow.Due('a', 1000 + TAtlasCounterpartFollow.cDelayMs - 1));
  Assert.IsTrue(mFollow.Due('a', 1000 + TAtlasCounterpartFollow.cDelayMs));
  Assert.IsFalse(mFollow.Due('a', 5000));
  Assert.AreEqual('a', mFollow.Shown);
  mFollow.Reset;
  Assert.IsTrue(mFollow.Due('a', 5001));
end;

procedure TAtlasCounterpartTests.FollowIgnoresEmptyAndRestartsOnChange;
var
  mFollow: TAtlasCounterpartFollow;
begin
  mFollow := Default(TAtlasCounterpartFollow);
  Assert.IsFalse(mFollow.Due('', 0));
  Assert.IsFalse(mFollow.Due('', 10000));
  Assert.IsFalse(mFollow.Due('a', 10000));
  Assert.IsFalse(mFollow.Due('b', 10000 + TAtlasCounterpartFollow.cDelayMs));
  Assert.IsFalse(mFollow.Due('a', 10000 + 2 * TAtlasCounterpartFollow.cDelayMs - 1));
  Assert.IsTrue(mFollow.Due('a', 10000 + 3 * TAtlasCounterpartFollow.cDelayMs));
end;

end.
