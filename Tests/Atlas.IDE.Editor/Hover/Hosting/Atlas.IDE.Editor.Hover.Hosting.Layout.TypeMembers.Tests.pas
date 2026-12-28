unit Atlas.IDE.Editor.Hover.Hosting.Layout.TypeMembers.Tests;

// Tests der Mitgliedertabelle im Hover über Records, Klassen und Interfaces (#3076): Lesen aus der Antwort des
// Servers (atlas.members), Zeilen ohne und mit geerbten, Text für „Liste kopieren“ und der Satz mit Kopf,
// Verweisen, zugeklappten Methoden, „+ n weitere“ und dem Wechsel zur published-Ansicht bei Komponenten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  THoverLayoutTypeMembersTests = class
  public
    /// <summary>atlas.members kommt mit Zusatz, Interfaces, Ausgelassenen und Sprungzielen nach Data.Facts.</summary>
    [Test]
    procedure ReadsMembersFromServer;
    /// <summary>Rows trennt Felder/Properties von Routinen und lässt geerbte auf Wunsch weg; Text für die Kopie.
    /// </summary>
    [Test]
    procedure RowsAndText;
    /// <summary>Tabelle: Kopf, Name als Verweis, Typ, Zusatz, deklarierender Typ bei geerbten, Methoden zu.</summary>
    [Test]
    procedure TableWithCollapsedMethods;
    /// <summary>Aufgeklappt stehen die Signaturen der Methoden darunter.</summary>
    [Test]
    procedure OpenMethodsShowSignatures;
    /// <summary>Über cFieldRows Feldern „+ n weitere“; der Schalter zeigt alle.</summary>
    [Test]
    procedure MoreFieldsLink;
    /// <summary>Komponente: zuerst published-Ansicht mit „Alle Mitglieder (n)“, umgeschaltet die Tabelle.</summary>
    [Test]
    procedure ComponentSwitchesViews;
    /// <summary>Ohne atlas.members keine Tabelle.</summary>
    [Test]
    procedure NoTableWithoutMembers;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Hosting.Items,
  Atlas.IDE.Editor.Hover.Hosting.Layout,
  Atlas.IDE.Editor.Hover.Hosting.View,
  Atlas.IDE.Editor.Hover.Hosting.Layout.TestSupport;

const
  cMembers = '"members":{"type":"TFoo","kind":"class","view":"members","interfaces":["IFoo"],"omitted":2,' +
    '"members":[' +
    '{"name":"FCount","kind":"field","visibility":"private","type":"Integer","declaringType":"TFoo",' +
    '"file":"C:\\P\\Foo.pas","line":10},' +
    '{"name":"Count","kind":"property","visibility":"public","type":"Integer","access":"read",' +
    '"declaringType":"TFoo","file":"C:\\P\\Foo.pas","line":12},' +
    '{"name":"Tag","kind":"property","visibility":"public","type":"NativeInt","access":"read/write",' +
    '"declaringType":"TBase","file":"C:\\P\\Base.pas","line":7},' +
    '{"name":"Load","kind":"method","visibility":"public","signature":"procedure Load(const AName: string)",' +
    '"directives":["virtual"],"declaringType":"TFoo","file":"C:\\P\\Foo.pas","line":14}]}';
  cPublished = '"published":{"members":[{"name":"Caption","type":"string",' +
    '"declaringClass":"TControl"}]}';

function DataOf(const AFields: string): TAtlasHoverData;
var
  mJson: TJSONValue;
begin
  mJson := TJSONObject.ParseJSONValue('{"contents":"x","atlas":{"declaration":"type TFoo = class"' + AFields +
    '}}');
  try
    Result := TAtlasHoverData.FromHover(mJson);
  finally
    mJson.Free;
  end;
end;

function LayoutOf(const AView: TAtlasHoverView): TAtlasHoverLayout;
begin
  Result := BuildLayout(HoverTestInput(AView, 600));
end;

/// <summary>Anzahl der Klickflächen der Art AKind mit Index AIndex (-1: jeder).</summary>
function HitCount(const ALayout: TAtlasHoverLayout; AKind: TAtlasHoverHitKind; AIndex: Integer): Integer;
var
  mHit: TAtlasHoverHit;
begin
  Result := 0;
  for mHit in ALayout.Hits do
  begin
    if (mHit.Kind = AKind) and ((AIndex < 0) or (mHit.Index = AIndex)) then
    begin
      Inc(Result);
    end;
  end;
end;

/// <summary>Zwölf eigene Felder F0 … F11.</summary>
function ManyFields: string;
var
  mIndex: Integer;
begin
  Result := '"members":{"type":"TBig","kind":"record","members":[';
  for mIndex := 0 to 11 do
  begin
    if mIndex > 0 then
    begin
      Result := Result + ',';
    end;
    Result := Result + Format('{"name":"F%d","kind":"field","type":"Byte","declaringType":"TBig"}', [mIndex]);
  end;
  Result := Result + ']}';
end;

{ THoverLayoutTypeMembersTests }

procedure THoverLayoutTypeMembersTests.ReadsMembersFromServer;
var
  mData: TAtlasHoverData;
begin
  mData := DataOf(',' + cMembers);
  Assert.IsTrue(mData.Facts.TypeMembers.Found);
  Assert.AreEqual('TFoo', mData.Facts.TypeMembers.TypeName);
  Assert.AreEqual('class', mData.Facts.TypeMembers.TypeKind);
  Assert.IsFalse(mData.Facts.TypeMembers.PublishedFirst);
  Assert.AreEqual(2, mData.Facts.TypeMembers.Omitted);
  Assert.AreEqual('IFoo', mData.Facts.TypeMembers.Interfaces[0]);
  Assert.AreEqual(4, Integer(Length(mData.Facts.TypeMembers.Members)));
  Assert.AreEqual('read', mData.Facts.TypeMembers.Members[1].Detail);
  Assert.AreEqual('virtual', mData.Facts.TypeMembers.Members[3].Detail);
  Assert.IsTrue(mData.Facts.TypeMembers.Members[3].IsRoutine);
  Assert.AreEqual('FCount', mData.Facts.TypeMembers.Members[0].Signature, 'ohne Signatur der Name');
  Assert.AreEqual(2, mData.Facts.TypeMembers.Members[2].Jump);
  Assert.AreEqual('C:\P\Base.pas', mData.Facts.Jumps[2].FileName);
  mData := Default(TAtlasHoverData);
end;

procedure THoverLayoutTypeMembersTests.RowsAndText;
var
  mData: TAtlasHoverData;
  mRows: TArray<Integer>;
begin
  mData := DataOf(',' + cMembers);
  mRows := mData.Facts.TypeMembers.Rows(False, True);
  Assert.AreEqual(3, Integer(Length(mRows)));
  mRows := mData.Facts.TypeMembers.Rows(False, False);
  Assert.AreEqual(2, Integer(Length(mRows)), 'Tag ist geerbt');
  mRows := mData.Facts.TypeMembers.Rows(True, True);
  Assert.AreEqual(3, mRows[0]);
  Assert.AreEqual('TFoo' + sLineBreak + 'FCount'#9'TFoo' + sLineBreak + 'Count'#9'TFoo' + sLineBreak +
    'procedure Load(const AName: string)'#9'TFoo', mData.Facts.TypeMembers.Text(False));
  mRows := nil;
  mData := Default(TAtlasHoverData);
end;

procedure THoverLayoutTypeMembersTests.TableWithCollapsedMethods;
var
  mLayout: TAtlasHoverLayout;
begin
  mLayout := LayoutOf(TAtlasHoverView.Create(DataOf(',' + cMembers)));
  Assert.IsTrue(HoverItemOf(mLayout, 'MITGLIEDER') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'FCount') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'NativeInt') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'read/write') >= 0, 'Zugriff als Zusatz');
  Assert.IsTrue(HoverItemOf(mLayout, 'TBase') >= 0, 'deklarierender Typ bei geerbten');
  Assert.IsTrue(HoverItemOf(mLayout, 'Methoden (1) ▸') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'procedure Load(const AName: string)') < 0, 'Methoden zugeklappt');
  Assert.IsTrue(HoverItemOf(mLayout, 'setzt um: IFoo') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, '2 nicht geladen') >= 0);
  Assert.AreEqual(3, HitCount(mLayout, TAtlasHoverHitKind.Jump, -1), 'je Feld und Property ein Verweis');
  Assert.AreEqual(1, HitCount(mLayout, TAtlasHoverHitKind.Published, Ord(TAtlasHoverPublishedToggle.TypeMethods)));
end;

procedure THoverLayoutTypeMembersTests.OpenMethodsShowSignatures;
var
  mView: TAtlasHoverView;
  mLayout: TAtlasHoverLayout;
begin
  mView := TAtlasHoverView.Create(DataOf(',' + cMembers));
  mView.Toggle(TAtlasHoverPublishedToggle.TypeMethods);
  mLayout := LayoutOf(mView);
  Assert.IsTrue(HoverItemOf(mLayout, 'Methoden (1) ▾') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'procedure Load(const AName: string)') >= 0);
  Assert.AreEqual(4, HitCount(mLayout, TAtlasHoverHitKind.Jump, -1));
end;

procedure THoverLayoutTypeMembersTests.MoreFieldsLink;
var
  mView: TAtlasHoverView;
  mLayout: TAtlasHoverLayout;
begin
  mView := TAtlasHoverView.Create(DataOf(',' + ManyFields));
  mLayout := LayoutOf(mView);
  Assert.IsTrue(HoverItemOf(mLayout, 'F9') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'F10') < 0);
  Assert.IsTrue(HoverItemOf(mLayout, '+ 2 weitere Mitglieder') >= 0);
  mView.Toggle(TAtlasHoverPublishedToggle.MoreTypeMembers);
  mLayout := LayoutOf(mView);
  Assert.IsTrue(HoverItemOf(mLayout, 'F11') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, '+ 2 weitere Mitglieder') < 0);
end;

procedure THoverLayoutTypeMembersTests.ComponentSwitchesViews;
var
  mView: TAtlasHoverView;
  mLayout: TAtlasHoverLayout;
begin
  mView := TAtlasHoverView.Create(DataOf(',' + cPublished + ',' + cMembers));
  Assert.IsFalse(mView.TypeMembersShown);
  mLayout := LayoutOf(mView);
  Assert.IsTrue(HoverItemOf(mLayout, 'Alle Mitglieder (4)') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'MITGLIEDER') < 0);
  mView.Toggle(TAtlasHoverPublishedToggle.TypeMembers);
  Assert.IsTrue(mView.TypeMembersShown);
  mLayout := LayoutOf(mView);
  Assert.IsTrue(HoverItemOf(mLayout, 'MITGLIEDER') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'published-Ansicht') >= 0);
  Assert.IsTrue(HoverItemOf(mLayout, 'Caption') < 0, 'published-Tabelle ausgeblendet');
end;

procedure THoverLayoutTypeMembersTests.NoTableWithoutMembers;
var
  mView: TAtlasHoverView;
  mLayout: TAtlasHoverLayout;
begin
  mView := TAtlasHoverView.Create(DataOf(''));
  Assert.IsFalse(mView.TypeMembersShown);
  mLayout := LayoutOf(mView);
  Assert.IsTrue(HoverItemOf(mLayout, 'MITGLIEDER') < 0);
  Assert.AreEqual(0, HitCount(mLayout, TAtlasHoverHitKind.Jump, -1));
end;

initialization
  TDUnitX.RegisterTestFixture(THoverLayoutTypeMembersTests);

end.
