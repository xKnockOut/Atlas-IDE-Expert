unit Editing.Internals.ReorderMember.Tests;

// Mitglied in der Klassendeklaration umordnen (#2373): Deklaration samt Doku,
// Sichtbarkeitswechsel, Rumpf, andere Typen, Ablehnungen.

interface

uses
  DUnitX.TestFramework,
  Editing.Internals.MethodOrder,
  Editing.Internals.ReorderMember;

type
  [TestFixture]
  TReorderMemberTests = class
  private
    function Plan(const AText: string; ASource, ATarget: Integer; AAfter, ADeclarationOnly: Boolean;
      APlacement: TMethodPlacement; out AResult: TReorderMemberResult; out AReason: string): Boolean;
  public
    [Test]
    procedure MovesDeclarationWithDocBefore;
    [Test]
    procedure MovesBehindIntoOtherSection;
    [Test]
    procedure BodyFollowsDeclarationOrder;
    [Test]
    procedure DeclarationOnlyKeepsBody;
    [Test]
    procedure PlacementOffKeepsBody;
    [Test]
    procedure DescendantGivesDown;
    [Test]
    procedure AncestorGivesUp;
    [Test]
    procedure UnrelatedTypeIsRejected;
    [Test]
    procedure SamePlaceIsRejected;
    [Test]
    procedure SharedLineIsRejected;
    [Test]
    procedure NoMemberIsRejected;
    [Test]
    procedure OverloadAndClassMethodKeepTheirBodies;
    [Test]
    procedure NestedTypeMovesInside;
    [Test]
    procedure BodyInIfdefStays;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache;

const
  // Zeilen: 5 A, 6 Doku B, 7 B, 9 C, 12 D (TBar), 15 E (TBaz).
  cKopf =
    'unit Reihe;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TFoo = class'#10 +
    '  private'#10 +
    '    procedure A;'#10 +
    '    /// Doku B'#10 +
    '    procedure B;'#10 +
    '  public'#10 +
    '    procedure C;'#10 +
    '  end;'#10 +
    '  TBar = class(TFoo)'#10 +
    '    procedure D;'#10 +
    '  end;'#10 +
    '  TBaz = class'#10 +
    '    procedure E;'#10 +
    '  end;'#10 +
    'implementation'#10;
  cRumpfe =
    #10'procedure TFoo.A;'#10'begin'#10'end;'#10 +
    #10'procedure TFoo.B;'#10'begin'#10'end;'#10 +
    #10'procedure TFoo.C;'#10'begin'#10'end;'#10 +
    #10'procedure TBar.D;'#10'begin'#10'end;'#10 +
    #10'procedure TBaz.E;'#10'begin'#10'end;'#10;
  cEnde = #10'end.';
  cText = cKopf + cRumpfe + cEnde;

{ TReorderMemberTests }

function TReorderMemberTests.Plan(const AText: string; ASource, ATarget: Integer; AAfter, ADeclarationOnly: Boolean;
  APlacement: TMethodPlacement; out AResult: TReorderMemberResult; out AReason: string): Boolean;
var
  mTree: TSyntaxTree;
  mRequest: TReorderMemberRequest;
begin
  mRequest := Default(TReorderMemberRequest);
  mRequest.SourceLine := ASource;
  mRequest.TargetLine := ATarget;
  mRequest.After := AAfter;
  mRequest.DeclarationOnly := ADeclarationOnly;
  mRequest.Options := TMethodOrderOptions.Create(APlacement);
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := TReorderMember.Plan(mTree, AText, mRequest, AResult, AReason);
  finally
    mTree.Free;
  end;
end;

procedure TReorderMemberTests.MovesDeclarationWithDocBefore;
var
  mResult: TReorderMemberResult;
  mReason: string;
begin
  Assert.IsTrue(Plan(cText, 7, 5, False, True, TMethodPlacement.Declaration, mResult, mReason), mReason);
  Assert.AreEqual('B', mResult.Name);
  Assert.AreEqual('A', mResult.TargetName);
  Assert.IsTrue(mResult.NewText.Contains('  private'#10'    /// Doku B'#10'    procedure B;'#10'    procedure A;'#10 +
    '  public'), mResult.NewText);
  Assert.IsFalse(mResult.VisibilityChanged);
  Assert.AreEqual('', mResult.MoveDirection);
end;

procedure TReorderMemberTests.MovesBehindIntoOtherSection;
var
  mResult: TReorderMemberResult;
  mReason: string;
begin
  Assert.IsTrue(Plan(cText, 5, 9, True, True, TMethodPlacement.Declaration, mResult, mReason), mReason);
  Assert.IsTrue(mResult.NewText.Contains('  private'#10'    /// Doku B'#10'    procedure B;'#10'  public'#10 +
    '    procedure C;'#10'    procedure A;'#10'  end;'), mResult.NewText);
  Assert.AreEqual('private', mResult.OldVisibility);
  Assert.AreEqual('public', mResult.NewVisibility);
  Assert.IsTrue(mResult.VisibilityChanged);
end;

procedure TReorderMemberTests.BodyFollowsDeclarationOrder;
var
  mResult: TReorderMemberResult;
  mReason: string;
begin
  Assert.IsTrue(Plan(cText, 5, 9, True, False, TMethodPlacement.Declaration, mResult, mReason), mReason);
  Assert.IsTrue(mResult.BodyMoved);
  Assert.IsTrue(Pos('procedure TFoo.C;', mResult.NewText) < Pos('procedure TFoo.A;', mResult.NewText),
    mResult.NewText);
  Assert.IsTrue(Pos('procedure TFoo.A;', mResult.NewText) < Pos('procedure TBar.D;', mResult.NewText),
    mResult.NewText);
end;

procedure TReorderMemberTests.DeclarationOnlyKeepsBody;
var
  mResult: TReorderMemberResult;
  mReason: string;
begin
  Assert.IsTrue(Plan(cText, 5, 9, True, True, TMethodPlacement.Declaration, mResult, mReason), mReason);
  Assert.IsFalse(mResult.BodyMoved);
  Assert.IsTrue(mResult.NewText.EndsWith(cRumpfe + cEnde));
end;

procedure TReorderMemberTests.PlacementOffKeepsBody;
var
  mResult: TReorderMemberResult;
  mReason: string;
begin
  Assert.IsTrue(Plan(cText, 5, 9, True, False, TMethodPlacement.Off, mResult, mReason), mReason);
  Assert.IsFalse(mResult.BodyMoved);
  Assert.IsTrue(mResult.NewText.EndsWith(cRumpfe + cEnde));
end;

procedure TReorderMemberTests.DescendantGivesDown;
var
  mResult: TReorderMemberResult;
  mReason: string;
begin
  Assert.IsTrue(Plan(cText, 5, 12, False, False, TMethodPlacement.Declaration, mResult, mReason), mReason);
  Assert.AreEqual('down', mResult.MoveDirection);
  Assert.AreEqual('TBar', mResult.TargetName);
  Assert.AreEqual('', mResult.NewText);
end;

procedure TReorderMemberTests.AncestorGivesUp;
var
  mResult: TReorderMemberResult;
  mReason: string;
begin
  Assert.IsTrue(Plan(cText, 12, 9, False, False, TMethodPlacement.Declaration, mResult, mReason), mReason);
  Assert.AreEqual('up', mResult.MoveDirection);
  Assert.AreEqual('D', mResult.Name);
  Assert.AreEqual('TFoo', mResult.TargetName);
end;

procedure TReorderMemberTests.UnrelatedTypeIsRejected;
var
  mResult: TReorderMemberResult;
  mReason: string;
begin
  Assert.IsFalse(Plan(cText, 5, 15, False, False, TMethodPlacement.Declaration, mResult, mReason));
  Assert.IsTrue(mReason.Contains('TBaz'), mReason);
  Assert.AreEqual('', mResult.MoveDirection);
end;

procedure TReorderMemberTests.SamePlaceIsRejected;
var
  mResult: TReorderMemberResult;
  mReason: string;
begin
  // A steht schon vor B (B beginnt mit seiner Doku in Zeile 6).
  Assert.IsFalse(Plan(cText, 5, 7, False, False, TMethodPlacement.Declaration, mResult, mReason));
  Assert.IsTrue(mReason.Contains('A'), mReason);
  Assert.IsFalse(Plan(cText, 7, 5, True, False, TMethodPlacement.Declaration, mResult, mReason), 'hinter A');
end;

procedure TReorderMemberTests.SharedLineIsRejected;
const
  cGeteilt =
    'unit Reihe;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TFoo = class'#10 +
    '    procedure A; procedure B;'#10 +
    '    procedure C;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.';
var
  mResult: TReorderMemberResult;
  mReason: string;
begin
  Assert.IsFalse(Plan(cGeteilt, 5, 4, False, False, TMethodPlacement.Declaration, mResult, mReason));
  Assert.AreNotEqual('', mReason);
  Assert.IsFalse(Plan(cGeteilt, 4, 5, True, False, TMethodPlacement.Declaration, mResult, mReason));
end;

procedure TReorderMemberTests.NoMemberIsRejected;
var
  mResult: TReorderMemberResult;
  mReason: string;
begin
  Assert.IsFalse(Plan(cText, 1, 5, False, False, TMethodPlacement.Declaration, mResult, mReason));
  Assert.AreNotEqual('', mReason);
  Assert.IsFalse(Plan(cText, 5, 1, False, False, TMethodPlacement.Declaration, mResult, mReason), 'Ziel');
end;

procedure TReorderMemberTests.OverloadAndClassMethodKeepTheirBodies;
const
  // Zeilen: 4 A(Integer), 5 A(string), 6 K.
  cUeberladen =
    'unit Reihe;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TFoo = class'#10 +
    '    procedure A(X: Integer); overload;'#10 +
    '    procedure A(const S: string); overload;'#10 +
    '    class procedure K;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    #10'procedure TFoo.A(X: Integer);'#10'begin'#10'end;'#10 +
    #10'procedure TFoo.A(const S: string);'#10'begin'#10'end;'#10 +
    #10'class procedure TFoo.K;'#10'begin'#10'end;'#10 +
    #10'end.';
var
  mResult: TReorderMemberResult;
  mReason: string;
begin
  Assert.IsTrue(Plan(cUeberladen, 5, 4, False, False, TMethodPlacement.Declaration, mResult, mReason), mReason);
  Assert.IsTrue(Pos('procedure TFoo.A(const S: string);', mResult.NewText) <
    Pos('procedure TFoo.A(X: Integer);', mResult.NewText), mResult.NewText);
  Assert.IsTrue(Plan(cUeberladen, 6, 4, False, False, TMethodPlacement.Declaration, mResult, mReason), mReason);
  Assert.AreEqual('K', mResult.Name);
  Assert.IsTrue(mResult.NewText.Contains('    class procedure K;'#10'    procedure A(X: Integer); overload;'),
    mResult.NewText);
  Assert.IsTrue(Pos('class procedure TFoo.K;', mResult.NewText) < Pos('procedure TFoo.A(X: Integer);',
    mResult.NewText), mResult.NewText);
end;

procedure TReorderMemberTests.NestedTypeMovesInside;
const
  // Zeilen: 6 X, 7 Y, 10 Z.
  cVerschachtelt =
    'unit Reihe;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TOuter = class'#10 +
    '  public type'#10 +
    '    TInner = class'#10 +
    '      procedure X;'#10 +
    '      procedure Y;'#10 +
    '    end;'#10 +
    '  public'#10 +
    '    procedure Z;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.';
var
  mResult: TReorderMemberResult;
  mReason: string;
begin
  Assert.IsTrue(Plan(cVerschachtelt, 7, 6, False, False, TMethodPlacement.Declaration, mResult, mReason), mReason);
  Assert.AreEqual('Y', mResult.Name);
  Assert.IsTrue(mResult.NewText.Contains('      procedure Y;'#10'      procedure X;'), mResult.NewText);
  Assert.IsFalse(Plan(cVerschachtelt, 7, 10, False, False, TMethodPlacement.Declaration, mResult, mReason),
    'äußerer Typ');
end;

procedure TReorderMemberTests.BodyInIfdefStays;
const
  cBedingt =
    'unit Reihe;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TFoo = class'#10 +
    '    procedure A;'#10 +
    '    procedure B;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    '{$IFDEF X}'#10 +
    'procedure TFoo.A;'#10'begin'#10'end;'#10 +
    '{$ENDIF}'#10 +
    #10'procedure TFoo.B;'#10'begin'#10'end;'#10 +
    #10'end.';
var
  mResult: TReorderMemberResult;
  mReason: string;
begin
  Assert.IsTrue(Plan(cBedingt, 4, 5, True, False, TMethodPlacement.Declaration, mResult, mReason), mReason);
  Assert.IsFalse(mResult.BodyMoved);
  Assert.IsTrue(mResult.NewText.Contains('{$IFDEF X}'#10'procedure TFoo.A;'), mResult.NewText);
end;

initialization
  TDUnitX.RegisterTestFixture(TReorderMemberTests);

end.
