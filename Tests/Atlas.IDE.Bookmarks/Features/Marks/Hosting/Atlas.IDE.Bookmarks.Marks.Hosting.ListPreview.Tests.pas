unit Atlas.IDE.Bookmarks.Marks.Hosting.ListPreview.Tests;

// Codevorschau beim Überfahren der Liste im Fenster „Lesezeichen“ (#2560):
// erscheint erst nach der Verzögerung, fragt die Quelle je Zeile einmal,
// verschwindet beim Verlassen, bei Esc und beim Klick; die bisherigen
// Ereignisse der Liste laufen weiter.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasListPreviewTests = class
  public
    [Test]
    procedure ShowsAfterDelayAndAsksOnce;
    [Test]
    procedure HidesWhenMouseLeaves;
    [Test]
    procedure EscAndClickHideAndChain;
    [Test]
    procedure NoTipWithoutPreview;
    /// <summary>Der Hinweis der Zeile (Ort) erschiene an derselben Stelle: Er steht in der Vorschau, solange es eine
    /// gibt, sonst bleibt er.</summary>
    [Test]
    procedure HintMovesIntoPreview;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.ComCtrls,
  Atlas.Plugin.Editor.CodeSnippet,
  Atlas.IDE.Bookmarks.Marks.Hosting.ListPreview;

type
  /// <summary>Liste mit Vorschau, Zähler der Fragen an die Quelle und der weitergereichten Ereignisse.</summary>
  TFixture = class
  public
    Host: TForm;
    List: TListView;
    Preview: TAtlasListPreview;
    Asked: Integer;
    Downs: Integer;
    Keys: Integer;
    Cursor: TPoint;
    Wanted: Boolean;
    constructor Create;
    destructor Destroy; override;
    procedure ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ListInfoTip(Sender: TObject; Item: TListItem; var InfoTip: string);
    /// <summary>Hinweis der Liste zur Zeile AItem.</summary>
    function Hint(AItem: TListItem): string;
  end;

const
  cPlace = 'C:\P\Kunde.pas:42 › TKunde.Laden';
  cRow: TRect = (Left: 100; Top: 100; Right: 300; Bottom: 116);

function SourceOf(AFixture: TFixture): TAtlasListPreviewSource;
begin
  Result :=
    function(AIndex: Integer; out ATitle: string; out ACode: TAtlasCodeSnippet): Boolean
    begin
      Inc(AFixture.Asked);
      ATitle := 'Prüfung · TKunde.Laden';
      ACode := TAtlasCodeSnippet.None;
      if AFixture.Wanted then
      begin
        ACode := TAtlasCodeSnippets.Cut('begin'#13#10'  Pruefen;'#13#10'end;', 1);
      end;
      Result := AFixture.Wanted;
    end;
end;

function CursorOf(AFixture: TFixture): TFunc<TPoint>;
begin
  Result :=
    function: TPoint
    begin
      Result := AFixture.Cursor;
    end;
end;

constructor TFixture.Create;
begin
  inherited Create;
  Host := TForm.CreateNew(nil);
  List := TListView.Create(Host);
  List.Parent := Host;
  List.OnMouseDown := ListMouseDown;
  List.OnKeyDown := ListKeyDown;
  List.OnInfoTip := ListInfoTip;
  Wanted := True;
  Cursor := Point(150, 108);
  Preview := TAtlasListPreview.Create(List, SourceOf(Self));
  Preview.CursorAt := CursorOf(Self);
end;

destructor TFixture.Destroy;
begin
  Host.Free;
  inherited Destroy;
end;

procedure TFixture.ListMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Inc(Downs);
end;

procedure TFixture.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  Inc(Keys);
end;

procedure TFixture.ListInfoTip(Sender: TObject; Item: TListItem; var InfoTip: string);
begin
  InfoTip := cPlace;
end;

function TFixture.Hint(AItem: TListItem): string;
begin
  Result := AItem.Caption;
  List.OnInfoTip(List, AItem, Result);
end;

{ TAtlasListPreviewTests }

procedure TAtlasListPreviewTests.ShowsAfterDelayAndAsksOnce;
var
  mFixture: TFixture;
  mNow: UInt64;
begin
  mFixture := TFixture.Create;
  try
    mNow := TThread.GetTickCount64;
    mFixture.Preview.Hover(0, cRow);
    Assert.AreEqual(0, mFixture.Preview.HoveredIndex);
    mFixture.Preview.Check(mNow);
    Assert.IsFalse(mFixture.Preview.Tip.IsShown, 'noch nicht nach der Verzögerung');
    mFixture.Preview.Check(mNow + TAtlasListPreview.cDelayMs + 1);
    Assert.IsTrue(mFixture.Preview.Tip.IsShown);
    Assert.AreEqual('Prüfung · TKunde.Laden', mFixture.Preview.Tip.Title);
    Assert.AreEqual(1, mFixture.Preview.Tip.Code.Marked);
    mFixture.Preview.Check(mNow + 2 * TAtlasListPreview.cDelayMs);
    mFixture.Preview.Hover(0, cRow);
    Assert.AreEqual(1, mFixture.Asked, 'je Zeile einmal');
  finally
    mFixture.Free;
  end;
end;

procedure TAtlasListPreviewTests.HidesWhenMouseLeaves;
var
  mFixture: TFixture;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Preview.Hover(0, cRow);
    mFixture.Preview.Check(TThread.GetTickCount64 + TAtlasListPreview.cDelayMs + 1);
    Assert.IsTrue(mFixture.Preview.Tip.IsShown);
    mFixture.Cursor := Point(10, 10);
    mFixture.Preview.Check(TThread.GetTickCount64 + TAtlasListPreview.cDelayMs + 1);
    Assert.IsFalse(mFixture.Preview.Tip.IsShown);
    Assert.AreEqual(-1, mFixture.Preview.HoveredIndex);
    // Andere Zeile: neu warten.
    mFixture.Preview.Hover(1, cRow);
    Assert.AreEqual(1, mFixture.Preview.HoveredIndex);
    mFixture.Preview.Hover(-1, TRect.Empty);
    Assert.AreEqual(-1, mFixture.Preview.HoveredIndex);
  finally
    mFixture.Free;
  end;
end;

procedure TAtlasListPreviewTests.EscAndClickHideAndChain;
var
  mFixture: TFixture;
  mKey: Word;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Preview.Hover(0, cRow);
    mFixture.Preview.Check(TThread.GetTickCount64 + TAtlasListPreview.cDelayMs + 1);
    mKey := VK_ESCAPE;
    mFixture.List.OnKeyDown(mFixture.List, mKey, []);
    Assert.IsFalse(mFixture.Preview.Tip.IsShown, 'Esc');
    Assert.AreEqual(0, Integer(mKey), 'Esc gehört der Vorschau');
    Assert.AreEqual(0, mFixture.Keys);
    mKey := VK_DOWN;
    mFixture.List.OnKeyDown(mFixture.List, mKey, []);
    Assert.AreEqual(1, mFixture.Keys, 'andere Tasten laufen weiter');
    mFixture.Preview.Hover(0, cRow);
    mFixture.Preview.Check(TThread.GetTickCount64 + TAtlasListPreview.cDelayMs + 1);
    mFixture.List.OnMouseDown(mFixture.List, mbLeft, [], 1, 1);
    Assert.IsFalse(mFixture.Preview.Tip.IsShown, 'Klick');
    Assert.AreEqual(1, mFixture.Downs);
  finally
    mFixture.Free;
  end;
end;

procedure TAtlasListPreviewTests.NoTipWithoutPreview;
var
  mFixture: TFixture;
begin
  mFixture := TFixture.Create;
  try
    mFixture.Wanted := False;
    mFixture.Preview.Hover(0, cRow);
    mFixture.Preview.Check(TThread.GetTickCount64 + TAtlasListPreview.cDelayMs + 1);
    Assert.IsFalse(mFixture.Preview.Tip.IsShown);
    Assert.AreEqual(1, mFixture.Asked);
  finally
    mFixture.Free;
  end;
end;

procedure TAtlasListPreviewTests.HintMovesIntoPreview;
var
  mFixture: TFixture;
  mItem: TListItem;
begin
  mFixture := TFixture.Create;
  try
    mItem := mFixture.List.Items.Add;
    mFixture.Preview.Hover(0, cRow);
    Assert.AreEqual('', mFixture.Hint(mItem), 'schon bevor die Vorschau steht');
    mFixture.Preview.Check(TThread.GetTickCount64 + TAtlasListPreview.cDelayMs + 1);
    Assert.IsTrue(mFixture.Preview.Tip.IsShown);
    Assert.AreEqual(cPlace, mFixture.Preview.Tip.Text);
    Assert.AreEqual('', mFixture.Hint(mItem));
    Assert.AreEqual(1, mFixture.Asked, 'je Zeile einmal');
    mFixture.Preview.Hide;
    mFixture.Wanted := False;
    mFixture.Preview.Hover(0, cRow);
    Assert.AreEqual(cPlace, mFixture.Hint(mItem), 'Vorschau aus');
    mFixture.Preview.Hide;
    Assert.AreEqual(cPlace, mFixture.Hint(mItem), 'keine Zeile überfahren');
  finally
    mFixture.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasListPreviewTests);

end.
