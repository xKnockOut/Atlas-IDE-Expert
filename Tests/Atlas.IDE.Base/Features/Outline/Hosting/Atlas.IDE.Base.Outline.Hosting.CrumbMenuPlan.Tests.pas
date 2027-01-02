unit Atlas.IDE.Base.Outline.Hosting.CrumbMenuPlan.Tests;

// Rechtsklick-Menü an den Gliedern (#1786): Einträge je Glied, Name,
// Signatur mit und ohne Rumpf, Pfad, Komponente zu Feld und Ereignis.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCrumbMenuTests = class
  public
    [Test]
    procedure ActionsFitTheCrumb;
    [Test]
    procedure NameAndSignature;
    [Test]
    procedure PathOfAllCrumbs;
    [Test]
    procedure ComponentOfFieldAndHandler;
    /// <summary>Ereignisse in Einträgen einer Sammlung (item … end&gt;) gehören keiner Komponente; danach zählt
    /// wieder die Komponente um die Sammlung.</summary>
    [Test]
    procedure CollectionItemsHaveNoComponent;
    /// <summary>Endet die Datei vor dem Semikolon des Kopfs, gilt der Text bis dahin.</summary>
    [Test]
    procedure SignatureUpToEndOfFile;
    /// <summary>Semikolon und Klammern in Texten und Kommentaren beenden die Signatur nicht (#4609).</summary>
    [Test]
    procedure SignatureSkipsTextsAndComments;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Common.Pascal.Parser,
  Lsp.Adapters.DocumentSymbols,
  Atlas.Plugin.Outline.Model,
  Atlas.Plugin.Outline.Breadcrumbs,
  Atlas.IDE.Base.Outline.Hosting.CrumbMenuPlan,
  Atlas.Plugin.Outline.TestSupport;

const
  cCode =
    'unit Kunden;'#13#10 +                                          // 0
    'interface'#13#10 +                                             // 1
    'type'#13#10 +                                                  // 2
    '  TKunde = class(TForm)'#13#10 +                               // 3
    '    btnSpeichern: TButton;'#13#10 +                            // 4
    '  private'#13#10 +                                             // 5
    '    procedure Laden(const AName: string;'#13#10 +              // 6
    '      ANeu: Boolean); overload;'#13#10 +                       // 7
    '    function Pruefe: Boolean; virtual; abstract;'#13#10 +      // 8
    '    procedure btnSpeichernClick(Sender: TObject);'#13#10 +     // 9
    '  end;'#13#10 +                                                // 10
    'implementation'#13#10 +                                        // 11
    'procedure TKunde.Laden(const AName: string;'#13#10 +           // 12
    '  ANeu: Boolean);'#13#10 +                                     // 13
    'begin'#13#10 +                                                 // 14
    'end;'#13#10 +                                                  // 15
    'procedure TKunde.btnSpeichernClick(Sender: TObject);'#13#10 +  // 16
    'begin'#13#10 +                                                 // 17
    'end;'#13#10 +                                                  // 18
    'end.';                                                         // 19

  cForm =
    'object Kunde: TKunde'#13#10 +
    '  OnCreate = FormCreate'#13#10 +
    '  object pnlUnten: TPanel'#13#10 +
    '    object btnSpeichern: TButton'#13#10 +
    '      Caption = ''Speichern'''#13#10 +
    '      OnClick = btnSpeichernClick'#13#10 +
    '    end'#13#10 +
    '  end'#13#10 +
    'end';

function Lines: TArray<string>;
begin
  Result := cCode.Split([#13#10]);
end;

function Nodes: TAtlasOutlineNodes;
begin
  Result := TOutlineTest.NodesOf(cCode);
end;

function NodeNamed(const AName: string): Integer;
var
  mNodes: TAtlasOutlineNodes;
begin
  mNodes := Nodes;
  for Result := 0 to High(mNodes) do
  begin
    if mNodes[Result].Name = AName then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

function CrumbsAt(ALine, ACharacter: Integer): TAtlasCrumbs;
begin
  Result := TAtlasBreadcrumbs.Path(Nodes, Lines,
    TAtlasCrumbRequest.Create(ALine, ACharacter, 'Kunden', True, [TAtlasCrumbPart.Visibility]));
end;

{ TAtlasCrumbMenuTests }

procedure TAtlasCrumbMenuTests.ActionsFitTheCrumb;
var
  mCrumbs: TAtlasCrumbs;
  mActions: TAtlasCrumbActions;
begin
  // Kunden › TKunde › private › Laden
  mCrumbs := CrumbsAt(6, 16);
  Assert.AreEqual(4, Integer(Length(mCrumbs)));
  Assert.AreEqual<TAtlasCrumbActions>([TAtlasCrumbAction.CopyPath, TAtlasCrumbAction.CopyUnitName,
    TAtlasCrumbAction.CopyFilePath], TAtlasCrumbMenu.ActionsOf(Nodes, mCrumbs[0], False), 'Unit-Glied');
  Assert.AreEqual<TAtlasCrumbActions>([TAtlasCrumbAction.CopyPath], TAtlasCrumbMenu.ActionsOf(Nodes, mCrumbs[2], True),
    'Schlüsselwort-Glied');
  mActions := TAtlasCrumbMenu.ActionsOf(Nodes, mCrumbs[3], False);
  Assert.AreEqual<TAtlasCrumbActions>([TAtlasCrumbAction.CopyPath, TAtlasCrumbAction.CopyName,
    TAtlasCrumbAction.CopyWithUnit, TAtlasCrumbAction.CopySignature, TAtlasCrumbAction.FindReferences,
    TAtlasCrumbAction.Rename],
    mActions, 'Methode');
  mActions := TAtlasCrumbMenu.ActionsOf(Nodes, mCrumbs[1], True);
  Assert.IsFalse(TAtlasCrumbAction.CopySignature in mActions, 'Typ ohne Signatur');
  Assert.IsTrue(TAtlasCrumbAction.ShowComponent in mActions);
end;

procedure TAtlasCrumbMenuTests.NameAndSignature;
begin
  Assert.AreEqual('TKunde.Laden', TAtlasCrumbMenu.NameOf(Nodes, NodeNamed('Laden')));
  Assert.AreEqual('procedure TKunde.Laden(const AName: string; ANeu: Boolean)',
    TAtlasCrumbMenu.SignatureOf(Nodes, Lines, NodeNamed('Laden')), 'aus dem Rumpf');
  Assert.AreEqual('function TKunde.Pruefe: Boolean', TAtlasCrumbMenu.SignatureOf(Nodes, Lines, NodeNamed('Pruefe')),
    'ohne Rumpf, Direktiven weg');
  Assert.AreEqual('', TAtlasCrumbMenu.SignatureOf(Nodes, Lines, NodeNamed('TKunde')));
  Assert.AreEqual('btnSpeichern', TAtlasCrumbMenu.MemberOf(Nodes, NodeNamed('btnSpeichern')));
  Assert.AreEqual('btnSpeichernClick', TAtlasCrumbMenu.MemberOf(Nodes, NodeNamed('btnSpeichernClick')));
  Assert.AreEqual('', TAtlasCrumbMenu.MemberOf(Nodes, NodeNamed('TKunde')));
end;

procedure TAtlasCrumbMenuTests.PathOfAllCrumbs;
begin
  Assert.AreEqual('Kunden › TKunde › private › Laden', TAtlasCrumbMenu.PathOf(CrumbsAt(6, 16)));
end;

procedure TAtlasCrumbMenuTests.ComponentOfFieldAndHandler;
begin
  Assert.AreEqual('btnSpeichern', TAtlasCrumbMenu.ComponentOf(cForm, 'btnSpeichern'), 'Feld');
  Assert.AreEqual('btnSpeichern', TAtlasCrumbMenu.ComponentOf(cForm, 'btnSpeichernClick'), 'Ereignis');
  Assert.AreEqual('Kunde', TAtlasCrumbMenu.ComponentOf(cForm, 'FormCreate'), 'Ereignis des Formulars');
  Assert.AreEqual('', TAtlasCrumbMenu.ComponentOf(cForm, 'Laden'));
  Assert.AreEqual('', TAtlasCrumbMenu.ComponentOf(cForm, 'Speichern'), 'Wert einer Eigenschaft');
end;

procedure TAtlasCrumbMenuTests.CollectionItemsHaveNoComponent;
const
  cGrid =
    'object Kunde: TKunde'#13#10 +
    '  object Grid: TDBGrid'#13#10 +
    '    Columns = <'#13#10 +
    '      item'#13#10 +
    '        OnTitleClick = SpalteClick'#13#10 +
    '      end>'#13#10 +
    '    OnDblClick = GridDblClick'#13#10 +
    '  end'#13#10 +
    'end';
begin
  Assert.AreEqual('', TAtlasCrumbMenu.ComponentOf(cGrid, 'SpalteClick'));
  Assert.AreEqual('Grid', TAtlasCrumbMenu.ComponentOf(cGrid, 'GridDblClick'));
end;

procedure TAtlasCrumbMenuTests.SignatureUpToEndOfFile;
begin
  // Nur die Zeilen bis zum Kopf von TKunde.Laden: Die Klammer ist noch offen.
  Assert.AreEqual('procedure TKunde.Laden(const AName: string;',
    TAtlasCrumbMenu.SignatureOf(Nodes, Copy(Lines, 0, 13), NodeNamed('Laden')));
end;

procedure TAtlasCrumbMenuTests.SignatureSkipsTextsAndComments;
  function SignatureOfP(const AHeader: string): string;
  var
    mCode: string;
    mNodes: TAtlasOutlineNodes;
    mNode: Integer;
  begin
    mCode := 'unit U;'#13#10'interface'#13#10 + AHeader + #13#10'procedure Q;'#13#10'implementation'#13#10'end.';
    mNodes := TOutlineTest.NodesOf(mCode);
    mNode := High(mNodes);
    while (mNode > 0) and (mNodes[mNode].Name <> 'P') do
    begin
      Dec(mNode);
    end;
    Result := TAtlasCrumbMenu.SignatureOf(mNodes, mCode.Split([#13#10]), mNode);
  end;

begin
  Assert.AreEqual('procedure P(ASep: Char = '')''; AEnd: Char = ''('')',
    SignatureOfP('procedure P(ASep: Char = '')''; AEnd: Char = ''('');'), 'Text');
  Assert.AreEqual('procedure P{ a; } (A: Integer)', SignatureOfP('procedure P { a; } (A: Integer);'), 'geschweift');
  Assert.AreEqual('procedure P(* ) b; *) (A: Integer)', SignatureOfP('procedure P (* ) b; *) (A: Integer);'),
    'Klammerstern');
  Assert.AreEqual('procedure P(A: Integer { eins; zwei; }; B: Integer)',
    SignatureOfP('procedure P(A: Integer { eins;'#13#10'  zwei; }; B: Integer);'), 'über zwei Zeilen');
  Assert.AreEqual('procedure P(A: Integer; B: Integer)',
    SignatureOfP('procedure P(A: Integer; // eins; (zwei)'#13#10'  B: Integer);'), 'Zeilenkommentar entfällt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCrumbMenuTests);

end.
