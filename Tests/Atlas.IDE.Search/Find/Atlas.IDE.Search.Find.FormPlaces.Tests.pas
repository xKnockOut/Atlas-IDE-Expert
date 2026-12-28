unit Atlas.IDE.Search.Find.FormPlaces.Tests;

// Tests für die Orte von Treffern in Formulardateien (#2291): Komponente und Eigenschaft zu einer Zeile einer Text-DFM,
// auch verschachtelt, in Sammlungen, Frames und mehrzeiligen Werten; dazu die Zeile der Trefferliste.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasFormPlacesTests = class
  public
    [Test]
    procedure FormFiles;
    [Test]
    procedure FormHeader;
    [Test]
    procedure NestedComponent;
    [Test]
    procedure PropertyOfForm;
    [Test]
    procedure AfterNestedEnd;
    [Test]
    procedure CollectionItems;
    [Test]
    procedure MultiLineValues;
    [Test]
    procedure InlineFrame;
    [Test]
    procedure OutsideRange;
    [Test]
    procedure HitTexts;
    [Test]
    procedure BinaryDataSpansLines;
    [Test]
    procedure ServiceAnswersLikeClass;
  end;

implementation

uses
  Atlas.IDE.Search.Find.Contract.FormPlaces,
  Atlas.IDE.Search.Find.FormPlaces;

function Kunden: TArray<string>;
begin
  Result := TArray<string>.Create(
    'object frmKunden: TfrmKunden',             // 1
    '  Caption = ''Kunden''',                   // 2
    '  object pnlKopf: TPanel',                 // 3
    '    Align = alTop',                        // 4
    '    object btnSpeichern: TButton',         // 5
    '      Font.Name = ''Tahoma''',             // 6
    '      OnClick = btnSpeichernClick',        // 7
    '    end',                                  // 8
    '    Caption = ''Kopf''',                   // 9
    '  end',                                    // 10
    '  object grdDaten: TDBGrid',               // 11
    '    Columns = <',                          // 12
    '      item',                               // 13
    '        FieldName = ''Nummer''',           // 14
    '      end',                                // 15
    '      item',                               // 16
    '        FieldName = ''Kunde''',            // 17
    '        Title.Caption = ''Kunde''',        // 18
    '      end>',                               // 19
    '    TabOrder = 1',                         // 20
    '  end',                                    // 21
    '  object memNotiz: TMemo',                 // 22
    '    Lines.Strings = (',                    // 23
    '      ''Zeile eins''',                     // 24
    '      ''Zeile (zwei''',                    // 25
    '      ''end'')',                           // 26
    '    Hint =',                               // 27
    '      ''Langer '' +',                      // 28
    '      ''Text''',                           // 29
    '    TabOrder = 2',                         // 30
    '  end',                                    // 31
    '  inline fraAdresse: TfraAdresse',         // 32
    '    inherited edtOrt: TEdit',              // 33
    '      Text = ''Berlin''',                  // 34
    '    end',                                  // 35
    '  end',                                    // 36
    'end');                                     // 37
end;

{ TAtlasFormPlacesTests }

procedure TAtlasFormPlacesTests.FormFiles;
begin
  Assert.IsTrue(TAtlasFormPlaces.IsFormFile('C:\Src\Kunden.dfm'));
  Assert.IsTrue(TAtlasFormPlaces.IsFormFile('Haupt.FMX'));
  Assert.IsFalse(TAtlasFormPlaces.IsFormFile('Kunden.pas'));
end;

procedure TAtlasFormPlacesTests.FormHeader;
var
  mPlace: TAtlasFormPlace;
begin
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 1);
  Assert.IsTrue(mPlace.Found);
  Assert.AreEqual('frmKunden', mPlace.FormName);
  Assert.AreEqual('', mPlace.ComponentPath);
  Assert.AreEqual('', mPlace.PropertyPath);
  Assert.AreEqual('frmKunden', mPlace.ComponentName);
end;

procedure TAtlasFormPlacesTests.NestedComponent;
var
  mPlace: TAtlasFormPlace;
begin
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 6);
  Assert.AreEqual('pnlKopf.btnSpeichern', mPlace.ComponentPath);
  Assert.AreEqual('Font.Name', mPlace.PropertyPath);
  Assert.AreEqual('btnSpeichern', mPlace.ComponentName);
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 5);
  Assert.AreEqual('pnlKopf.btnSpeichern', mPlace.ComponentPath, 'Kopfzeile');
  Assert.AreEqual('', mPlace.PropertyPath);
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 8);
  Assert.AreEqual('pnlKopf.btnSpeichern', mPlace.ComponentPath, 'end gehört zum Block');
end;

procedure TAtlasFormPlacesTests.PropertyOfForm;
var
  mPlace: TAtlasFormPlace;
begin
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 2);
  Assert.AreEqual('', mPlace.ComponentPath);
  Assert.AreEqual('Caption', mPlace.PropertyPath);
  Assert.AreEqual('frmKunden', mPlace.ComponentName);
end;

procedure TAtlasFormPlacesTests.AfterNestedEnd;
var
  mPlace: TAtlasFormPlace;
begin
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 9);
  Assert.AreEqual('pnlKopf', mPlace.ComponentPath);
  Assert.AreEqual('Caption', mPlace.PropertyPath);
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 20);
  Assert.AreEqual('grdDaten', mPlace.ComponentPath, 'nach end> wieder in der Komponente');
  Assert.AreEqual('TabOrder', mPlace.PropertyPath);
end;

procedure TAtlasFormPlacesTests.CollectionItems;
var
  mPlace: TAtlasFormPlace;
begin
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 14);
  Assert.AreEqual('grdDaten', mPlace.ComponentPath);
  Assert.AreEqual('Columns[0].FieldName', mPlace.PropertyPath);
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 18);
  Assert.AreEqual('Columns[1].Title.Caption', mPlace.PropertyPath);
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 16);
  Assert.AreEqual('Columns[1]', mPlace.PropertyPath, 'item');
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 12);
  Assert.AreEqual('Columns', mPlace.PropertyPath);
end;

procedure TAtlasFormPlacesTests.MultiLineValues;
var
  mPlace: TAtlasFormPlace;
begin
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 26);
  Assert.AreEqual('memNotiz', mPlace.ComponentPath);
  Assert.AreEqual('Lines.Strings', mPlace.PropertyPath, 'Klammer im Text zählt nicht, end im Text auch nicht');
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 29);
  Assert.AreEqual('Hint', mPlace.PropertyPath, 'Text in der nächsten Zeile, mit + fortgesetzt');
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 30);
  Assert.AreEqual('TabOrder', mPlace.PropertyPath);
end;

procedure TAtlasFormPlacesTests.InlineFrame;
var
  mPlace: TAtlasFormPlace;
begin
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 34);
  Assert.AreEqual('fraAdresse.edtOrt', mPlace.ComponentPath);
  Assert.AreEqual('Text', mPlace.PropertyPath);
  Assert.AreEqual('edtOrt', mPlace.ComponentName);
  mPlace := TAtlasFormPlaces.PlaceAt(Kunden, 37);
  Assert.AreEqual('', mPlace.ComponentPath, 'letztes end: das Formular');
  Assert.IsTrue(mPlace.Found);
end;

procedure TAtlasFormPlacesTests.OutsideRange;
begin
  Assert.IsFalse(TAtlasFormPlaces.PlaceAt(Kunden, 0).Found);
  Assert.IsFalse(TAtlasFormPlaces.PlaceAt(Kunden, 38).Found);
  Assert.IsFalse(TAtlasFormPlaces.PlaceAt(TArray<string>.Create('', 'Kein Formular'), 2).Found);
end;

procedure TAtlasFormPlacesTests.HitTexts;
var
  mLines: TArray<string>;
begin
  mLines := Kunden;
  Assert.AreEqual('btnSpeichern · Font.Name = ''Tahoma''',
    TAtlasFormPlaces.HitText(TAtlasFormPlaces.PlaceAt(mLines, 6), mLines[5]));
  Assert.AreEqual('grdDaten · Columns[1].FieldName = ''Kunde''',
    TAtlasFormPlaces.HitText(TAtlasFormPlaces.PlaceAt(mLines, 17), mLines[16]));
  Assert.AreEqual('memNotiz · Lines.Strings: ''Zeile eins''',
    TAtlasFormPlaces.HitText(TAtlasFormPlaces.PlaceAt(mLines, 24), mLines[23]));
  Assert.AreEqual('pnlKopf · object pnlKopf: TPanel',
    TAtlasFormPlaces.HitText(TAtlasFormPlaces.PlaceAt(mLines, 3), mLines[2]));
  Assert.AreEqual('Kein Formular', TAtlasFormPlaces.HitText(Default(TAtlasFormPlace), '  Kein Formular'));
end;

function Bild: TArray<string>;
begin
  Result := TArray<string>.Create(
    'object frmBild: TfrmBild',                 // 1
    '  object imgLogo: TImage',                 // 2
    '    Picture.Data = {',                     // 3
    '      0954506E67496D616765}',              // 4
    '    Stretch = True',                       // 5
    '    Hint = {00}',                          // 6
    '    Tag = 7',                              // 7
    '  end',                                    // 8
    'end');                                     // 9
end;

procedure TAtlasFormPlacesTests.BinaryDataSpansLines;
var
  mPlace: TAtlasFormPlace;
begin
  mPlace := TAtlasFormPlaces.PlaceAt(Bild, 4);
  Assert.AreEqual('imgLogo', mPlace.ComponentPath);
  Assert.AreEqual('Picture.Data', mPlace.PropertyPath, 'Binärdaten bis zur schließenden Klammer');
  mPlace := TAtlasFormPlaces.PlaceAt(Bild, 5);
  Assert.AreEqual('Stretch', mPlace.PropertyPath, 'nach } wieder Eigenschaften');
  mPlace := TAtlasFormPlaces.PlaceAt(Bild, 7);
  Assert.AreEqual('Tag', mPlace.PropertyPath, 'Binärdaten in einer Zeile lassen nichts offen');
  mPlace := TAtlasFormPlaces.PlaceAt(Bild, 8);
  Assert.AreEqual('imgLogo', mPlace.ComponentPath);
  Assert.AreEqual('', mPlace.PropertyPath);
end;

procedure TAtlasFormPlacesTests.ServiceAnswersLikeClass;
var
  mService: IAtlasFormPlaces;
  mLines: TArray<string>;
  mPlace: TAtlasFormPlace;
begin
  mService := TAtlasFormPlacesService.Create;
  mLines := Kunden;
  Assert.IsTrue(mService.IsFormFile('Kunden.dfm'));
  Assert.IsFalse(mService.IsFormFile('Kunden.pas'));
  mPlace := mService.PlaceAt(mLines, 14);
  Assert.AreEqual('grdDaten', mPlace.ComponentPath);
  Assert.AreEqual('Columns[0].FieldName', mPlace.PropertyPath);
  Assert.AreEqual('grdDaten · Columns[0].FieldName = ''Nummer''', mService.HitText(mPlace, mLines[13]));
end;

end.
