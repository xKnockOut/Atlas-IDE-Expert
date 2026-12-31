unit Atlas.IDE.Designer.Forms.Internals.ButtonBar.Tests;

// Tests der Knopfleiste (#732): Rollen aus Caption, Name, ModalResult und
// eigenen Begriffen, Reihenfolge, jede Lage, Anchors, häufigste Höhe und
// Handler, die selbst schließen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasButtonBarTests = class
  public
    [Test]
    procedure RolesFromCaptionAndName;
    [Test]
    procedure ModalResultDecides;
    [Test]
    procedure CustomTerms;
    [Test]
    procedure OrderPutsOtherBeforeHelp;
    [Test]
    procedure BottomRight;
    [Test]
    procedure OtherPositions;
    [Test]
    procedure Anchors;
    [Test]
    procedure CommonHeight;
    [Test]
    procedure HandlerCloses;
    [Test]
    procedure OtherLastWhenHelpLeads;
    [Test]
    procedure UnnamedButtonIsOther;
    [Test]
    procedure ArrangesForHosting;
  end;

implementation

uses
  System.Types,
  Atlas.IDE.Designer.Forms.Internals.ButtonBar,
  Atlas.IDE.Designer.Forms.Contract.ButtonBar;

/// <summary>Prüfling als IAtlasButtonBar.</summary>
function ButtonBarLogic: IAtlasButtonBar;
begin
  Result := TAtlasButtonBar.Create;
end;

const
  /// <summary>Beschriftungen wie in der Sprachtabelle des Moduls.</summary>
  cTerms = 'ok=OK|Speichern|Übernehmen und schließen|Fertig|Ja; cancel=Abbrechen|Schließen|Nein; ' +
    'apply=Übernehmen|Anwenden; help=Hilfe|?; ok=Save; cancel=Cancel';

{ TAtlasButtonBarTests }

procedure TAtlasButtonBarTests.RolesFromCaptionAndName;
begin
  Assert.AreEqual<TAtlasButtonRole>(TAtlasButtonRole.Ok, ButtonBarLogic.RoleOf('Button1', '&OK', 0, cTerms));
  Assert.AreEqual<TAtlasButtonRole>(TAtlasButtonRole.Cancel,
    ButtonBarLogic.RoleOf('Button2', '&Abbrechen', 0, cTerms));
  Assert.AreEqual<TAtlasButtonRole>(TAtlasButtonRole.Apply, ButtonBarLogic.RoleOf('Button3', 'Übernehmen', 0, cTerms));
  Assert.AreEqual<TAtlasButtonRole>(TAtlasButtonRole.Ok,
    ButtonBarLogic.RoleOf('Button4', 'ÜBERNEHMEN UND SCHLIEßEN', 0, cTerms));
  Assert.AreEqual<TAtlasButtonRole>(TAtlasButtonRole.Help,
    ButtonBarLogic.RoleOf('btnHilfe', 'Mehr …', 0, cTerms), 'Name');
  Assert.AreEqual<TAtlasButtonRole>(TAtlasButtonRole.Other, ButtonBarLogic.RoleOf('btnDrucken', 'Drucken', 0, cTerms));
end;

procedure TAtlasButtonBarTests.ModalResultDecides;
begin
  Assert.AreEqual<TAtlasButtonRole>(TAtlasButtonRole.Ok,
    ButtonBarLogic.RoleOf('btnCancel', 'Abbrechen', TAtlasButtonBar.cMrYes, ''));
  Assert.AreEqual<TAtlasButtonRole>(TAtlasButtonRole.Cancel,
    ButtonBarLogic.RoleOf('btnOk', 'OK', TAtlasButtonBar.cMrNo, ''));
end;

procedure TAtlasButtonBarTests.CustomTerms;
var
  mRole: TAtlasButtonRole;
begin
  Assert.AreEqual<TAtlasButtonRole>(TAtlasButtonRole.Ok,
    ButtonBarLogic.RoleOf('Button1', 'Weiter', 0, 'ok=Weiter|Los; cancel=Zurück'));
  Assert.AreEqual<TAtlasButtonRole>(TAtlasButtonRole.Cancel,
    ButtonBarLogic.RoleOf('Button1', 'OK', 0, 'cancel=ok;' + cTerms),
    'eigene Begriffe gehen vor');
  Assert.IsFalse(TAtlasButtonBar.TryParseRole('quatsch', mRole));
end;

procedure TAtlasButtonBarTests.OrderPutsOtherBeforeHelp;
var
  mOrder: TArray<Integer>;
begin
  mOrder := ButtonBarLogic.Order([TAtlasButtonRole.Help, TAtlasButtonRole.Other, TAtlasButtonRole.Cancel,
    TAtlasButtonRole.Ok, TAtlasButtonRole.Other], TAtlasButtonBar.cDefaultOrder);
  Assert.AreEqual(3, mOrder[0], 'OK zuerst');
  Assert.AreEqual(2, mOrder[1]);
  Assert.AreEqual(1, mOrder[2], 'other in bisheriger Folge');
  Assert.AreEqual(4, mOrder[3]);
  Assert.AreEqual(0, mOrder[4], 'Hilfe zuletzt');
end;

procedure TAtlasButtonBarTests.BottomRight;
var
  mRects: TArray<TRect>;
begin
  mRects := ButtonBarLogic.Layout(3, TSize.Create(75, 25), TAtlasButtonBarPosition.BottomRight, Rect(0, 0, 400, 300),
    8, 6);
  Assert.AreEqual(392, mRects[2].Right);
  Assert.AreEqual(317, mRects[2].Left);
  Assert.AreEqual(311, mRects[1].Right, 'Abstand 6');
  Assert.AreEqual(155, mRects[0].Left);
  Assert.AreEqual(267, mRects[0].Top);
end;

procedure TAtlasButtonBarTests.OtherPositions;
var
  mRects: TArray<TRect>;
begin
  mRects := ButtonBarLogic.Layout(2, TSize.Create(75, 25), TAtlasButtonBarPosition.BottomLeft, Rect(0, 0, 400, 300), 8,
    8);
  Assert.AreEqual(8, mRects[0].Left);
  Assert.AreEqual(91, mRects[1].Left);
  mRects := ButtonBarLogic.Layout(2, TSize.Create(75, 25), TAtlasButtonBarPosition.RightTop, Rect(0, 0, 400, 300), 8,
    8);
  Assert.AreEqual(317, mRects[0].Left);
  Assert.AreEqual(8, mRects[0].Top);
  Assert.AreEqual(41, mRects[1].Top, 'darunter');
  mRects := ButtonBarLogic.Layout(2, TSize.Create(75, 25), TAtlasButtonBarPosition.RightBottom, Rect(0, 0, 400, 300),
    8, 8);
  Assert.AreEqual(267, mRects[1].Top, 'letzter unten');
  Assert.AreEqual(234, mRects[0].Top);
  Assert.AreEqual<TAtlasButtonBarPosition>(TAtlasButtonBarPosition.RightTop, ButtonBarLogic.PositionOf('RIGHTTOP'));
  Assert.AreEqual<TAtlasButtonBarPosition>(TAtlasButtonBarPosition.BottomRight, ButtonBarLogic.PositionOf(''));
end;

procedure TAtlasButtonBarTests.Anchors;
begin
  Assert.AreEqual<TAtlasButtonAnchors>([TAtlasButtonAnchor.Right,
    TAtlasButtonAnchor.Bottom], ButtonBarLogic.AnchorsOf(TAtlasButtonBarPosition.BottomRight));
  Assert.AreEqual<TAtlasButtonAnchors>([TAtlasButtonAnchor.Left,
    TAtlasButtonAnchor.Bottom], ButtonBarLogic.AnchorsOf(TAtlasButtonBarPosition.BottomLeft));
  Assert.AreEqual<TAtlasButtonAnchors>([TAtlasButtonAnchor.Top,
    TAtlasButtonAnchor.Right], ButtonBarLogic.AnchorsOf(TAtlasButtonBarPosition.RightTop));
end;

procedure TAtlasButtonBarTests.CommonHeight;
begin
  Assert.AreEqual(25, ButtonBarLogic.CommonHeight([25, 31, 25, 0]));
  Assert.AreEqual(31, ButtonBarLogic.CommonHeight([31, 25]), 'Gleichstand: der erste');
  Assert.AreEqual(0, ButtonBarLogic.CommonHeight([]));
end;

procedure TAtlasButtonBarTests.HandlerCloses;
const
  cSource =
    'implementation' + #13#10 +
    'procedure TForm1.btnOkClick(Sender: TObject);' + #13#10 +
    'begin' + #13#10 +
    '  Speichern;' + #13#10 +
    '  Close;' + #13#10 +
    'end;' + #13#10 +
    'procedure TForm1.btnCancelClick(Sender: TObject);' + #13#10 +
    'begin' + #13#10 +
    '  Verwerfen;' + #13#10 +
    'end;' + #13#10 +
    'procedure TForm1.btnApplyClick(Sender: TObject);' + #13#10 +
    'begin' + #13#10 +
    '  ModalResult := mrOk;' + #13#10 +
    'end;' + #13#10 +
    'end.';
begin
  Assert.IsTrue(ButtonBarLogic.HandlerCloses(cSource, 'btnOkClick'));
  Assert.IsFalse(ButtonBarLogic.HandlerCloses(cSource, 'btnCancelClick'));
  Assert.IsTrue(ButtonBarLogic.HandlerCloses(cSource, 'BTNAPPLYCLICK'));
  Assert.IsFalse(ButtonBarLogic.HandlerCloses(cSource, 'Fehlt'));
  Assert.IsFalse(ButtonBarLogic.HandlerCloses(cSource, ''));
end;

procedure TAtlasButtonBarTests.OtherLastWhenHelpLeads;
var
  mOrder: TArray<Integer>;
begin
  // Steht Hilfe vorn, kommen weitere Knöpfe ans Ende statt vor die Hilfe.
  mOrder := ButtonBarLogic.Order([TAtlasButtonRole.Other, TAtlasButtonRole.Ok, TAtlasButtonRole.Help], 'help,ok');
  Assert.AreEqual(2, mOrder[0]);
  Assert.AreEqual(1, mOrder[1]);
  Assert.AreEqual(0, mOrder[2]);
end;

procedure TAtlasButtonBarTests.UnnamedButtonIsOther;
begin
  Assert.AreEqual<TAtlasButtonRole>(TAtlasButtonRole.Other, ButtonBarLogic.RoleOf('', '', 0, cTerms));
end;

procedure TAtlasButtonBarTests.ArrangesForHosting;
var
  mBar: IAtlasButtonBar;
  mRects: TArray<TRect>;
begin
  mBar := TAtlasButtonBar.Create;
  Assert.AreEqual<TAtlasButtonRole>(TAtlasButtonRole.Cancel, mBar.RoleOf('Button2', '&Abbrechen', 0, cTerms));
  Assert.AreEqual<TAtlasButtonRole>(TAtlasButtonRole.Ok, mBar.RoleOf('btnX', 'X', TAtlasButtonBar.cMrOk, ''));
  Assert.AreEqual('cancel', mBar.RoleName(TAtlasButtonRole.Cancel));
  Assert.AreEqual('other', ButtonBarLogic.RoleName(TAtlasButtonRole.Other));
  Assert.AreEqual<TAtlasButtonBarPosition>(TAtlasButtonBarPosition.BottomLeft, mBar.PositionOf('bottomleft'));
  Assert.AreEqual(1, mBar.Order([TAtlasButtonRole.Cancel, TAtlasButtonRole.Ok], TAtlasButtonBar.cDefaultOrder)[0]);
  mRects := mBar.Layout(2, TSize.Create(75, 25), TAtlasButtonBarPosition.BottomLeft, Rect(0, 0, 400, 300), 8, 8);
  Assert.AreEqual(91, mRects[1].Left);
  Assert.AreEqual<TAtlasButtonAnchors>([TAtlasButtonAnchor.Left, TAtlasButtonAnchor.Bottom],
    mBar.AnchorsOf(TAtlasButtonBarPosition.BottomLeft));
  Assert.AreEqual(23, mBar.CommonHeight([23, 23, 30]));
  Assert.IsTrue(mBar.HandlerCloses('implementation' + #13#10 + 'procedure TForm1.btnOkClick(Sender: TObject);' +
    #13#10 + 'begin' + #13#10 +
    '  Close;' + #13#10 + 'end;', 'btnOkClick'));
end;

end.
