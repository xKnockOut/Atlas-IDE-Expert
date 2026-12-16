unit Atlas.Text.Names.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTextNamesTests = class
  public
    [Test]
    procedure LastPartBehindLastDot;
    [Test]
    procedure QualifiedWithoutContainer;
    [Test]
    procedure UnitNameOnlyForPas;
    [Test]
    procedure PascalFileByExtension;
    [Test]
    procedure KeyWithoutHashStripsLeadingHashes;
    [Test]
    procedure ContainerBeforeLastDot;
    [Test]
    procedure AmpersandOnlyInFront;
    [Test]
    procedure GenericsAndUnitPrefixDropped;
    [Test]
    procedure TypePrefixOnlyBeforeCapital;
    [Test]
    procedure CapitalizedFirstLetter;
    [Test]
    procedure ReservedWordsWithoutDirectives;
    [Test]
    procedure InterfaceByCapitalAfterI;
    [Test]
    procedure CompareIgnoresCaseFirst;
    [Test]
    procedure ListSplitAndSearched;
    [Test]
    procedure SectionKeywords;
    [Test]
    procedure SameTypesFolderKeyRelativeTo;
    [Test]
    procedure AsciiIdentifierWithoutLeadingDigit;
  end;

implementation

uses
  Atlas.Text.Names,
  System.SysUtils;

{ TTextNamesTests }

procedure TTextNamesTests.LastPartBehindLastDot;
begin
  Assert.AreEqual('Run', TTextNames.LastPart('Unit1.TWorker.Run'));
  Assert.AreEqual('Run', TTextNames.LastPart('Run'));
  Assert.AreEqual('', TTextNames.LastPart('TWorker.'));
end;

procedure TTextNamesTests.QualifiedWithoutContainer;
begin
  Assert.AreEqual('TFoo.Bar', TTextNames.Qualified('TFoo', 'Bar'));
  Assert.AreEqual('Bar', TTextNames.Qualified('', 'Bar'));
end;

procedure TTextNamesTests.UnitNameOnlyForPas;
begin
  Assert.AreEqual('Firma.Kunden', TTextNames.UnitNameOf('Src/Firma.Kunden.PAS'));
  Assert.AreEqual('', TTextNames.UnitNameOf('Projekt.dpr'));
end;

procedure TTextNamesTests.PascalFileByExtension;
begin
  Assert.IsTrue(TTextNames.IsPascalFile('A.PAS'));
  Assert.IsTrue(TTextNames.IsPascalFile('App.dpr'));
  Assert.IsTrue(TTextNames.IsPascalFile('Pkg.dpk'));
  Assert.IsFalse(TTextNames.IsPascalFile('Main.dfm'));
  Assert.IsFalse(TTextNames.IsPascalFile('Ohne'));
end;

procedure TTextNamesTests.KeyWithoutHashStripsLeadingHashes;
begin
  Assert.AreEqual('753', TTextNames.KeyWithoutHash(' #753 '));
  Assert.AreEqual('7', TTextNames.KeyWithoutHash('##7'));
  Assert.AreEqual('ATL-123', TTextNames.KeyWithoutHash('ATL-123'));
  Assert.AreEqual('', TTextNames.KeyWithoutHash('#'));
end;

procedure TTextNamesTests.ContainerBeforeLastDot;
begin
  Assert.AreEqual('Unit1.TWorker', TTextNames.ContainerOf('Unit1.TWorker.Run'));
  Assert.AreEqual('', TTextNames.ContainerOf('Run'));
end;

procedure TTextNamesTests.AmpersandOnlyInFront;
begin
  Assert.AreEqual('Type', TTextNames.WithoutAmpersand('&Type'));
  Assert.AreEqual('A&B', TTextNames.WithoutAmpersand('A&B'));
end;

procedure TTextNamesTests.GenericsAndUnitPrefixDropped;
begin
  Assert.AreEqual('TObjectList', TTextNames.WithoutGenerics(' TObjectList<TOrder> '));
  Assert.AreEqual('System.TList', TTextNames.WithoutGenerics('System.TList<T>'));
  Assert.AreEqual('TList', TTextNames.BareTypeName('System.Generics.Collections.TList<Integer>'));
  Assert.AreEqual('TKunde', TTextNames.BareTypeName('TKunde'));
end;

procedure TTextNamesTests.TypePrefixOnlyBeforeCapital;
begin
  Assert.AreEqual('Kunde', TTextNames.WithoutTypePrefix('TKunde'));
  Assert.AreEqual('Tabelle', TTextNames.WithoutTypePrefix('Tabelle'));
  Assert.AreEqual('T', TTextNames.WithoutTypePrefix('T'));
end;

procedure TTextNamesTests.CapitalizedFirstLetter;
begin
  Assert.AreEqual('Wert', TTextNames.Capitalized('wert'));
  Assert.AreEqual('', TTextNames.Capitalized(''));
end;

procedure TTextNamesTests.ReservedWordsWithoutDirectives;
begin
  Assert.IsTrue(TTextNames.IsReservedWord('Begin'));
  Assert.IsTrue(TTextNames.IsReservedWord('out'));
  Assert.IsFalse(TTextNames.IsReservedWord('read'));
  Assert.IsFalse(TTextNames.IsReservedWord('Wert'));
end;

procedure TTextNamesTests.InterfaceByCapitalAfterI;
begin
  Assert.IsTrue(TTextNames.LooksLikeInterface('Unit1.IKunde'));
  Assert.IsFalse(TTextNames.LooksLikeInterface('Index'));
  Assert.IsFalse(TTextNames.LooksLikeInterface('I'));
end;

procedure TTextNamesTests.CompareIgnoresCaseFirst;
begin
  Assert.IsTrue(TTextNames.Compare('alpha', 'Beta') < 0);
  Assert.IsTrue(TTextNames.Compare('Beta', 'alpha') > 0);
  Assert.AreNotEqual(0, TTextNames.Compare('Name', 'name'), 'Gleichstand wird nach Groß-/Kleinschreibung entschieden');
  Assert.AreEqual(0, TTextNames.Compare('Name', 'Name'));
end;

procedure TTextNamesTests.ListSplitAndSearched;
var
  mNames: TArray<string>;
begin
  mNames := TTextNames.SplitList(' A, ,B ,');
  Assert.AreEqual(2, Integer(Length(mNames)));
  Assert.AreEqual('A', mNames[0]);
  Assert.AreEqual('B', mNames[1]);
  Assert.IsTrue(TTextNames.InList('FA, FListe,FB', 'fliste'));
  Assert.IsFalse(TTextNames.InList('FA, FListe', 'Liste'));
  mNames := nil;
end;

procedure TTextNamesTests.SectionKeywords;
begin
  Assert.AreEqual('interface', TTextNames.SectionKeyword(True));
  Assert.AreEqual('implementation', TTextNames.SectionKeyword(False));
end;

procedure TTextNamesTests.SameTypesFolderKeyRelativeTo;
begin
  Assert.IsTrue(TTextNames.SameTypes(TArray<string>.Create('TList<Integer>', 'string'),
    TArray<string>.Create('tlist< integer >', 'String')));
  Assert.IsFalse(TTextNames.SameTypes(TArray<string>.Create('Integer'), TArray<string>.Create('Integer', 'Byte')));
  Assert.IsFalse(TTextNames.SameTypes(TArray<string>.Create('Integer'), TArray<string>.Create('Int64')));
  Assert.AreEqual('c:\projekte\atlas', TTextNames.FolderKey('C:/Projekte/Atlas/'));
  Assert.AreEqual('\', TTextNames.FolderKey('\'));
  Assert.AreEqual('Src' + PathDelim + 'A.pas',
    TTextNames.RelativeTo('Root', 'Root' + PathDelim + 'Src' + PathDelim + 'A.pas'));
  Assert.AreEqual('Anders' + PathDelim + 'A.pas', TTextNames.RelativeTo('Root', 'Anders' + PathDelim + 'A.pas'));
  Assert.AreEqual('A.pas', TTextNames.RelativeTo('', 'A.pas'));
end;

procedure TTextNamesTests.AsciiIdentifierWithoutLeadingDigit;
begin
  Assert.IsTrue(TTextNames.IsAsciiIdentifier('_Button1'));
  Assert.IsTrue(TTextNames.IsAsciiIdentifier('x'));
  Assert.IsFalse(TTextNames.IsAsciiIdentifier(''));
  Assert.IsFalse(TTextNames.IsAsciiIdentifier('1Button'));
  Assert.IsFalse(TTextNames.IsAsciiIdentifier('Form.Button'));
  Assert.IsFalse(TTextNames.IsAsciiIdentifier('Größe'));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextNamesTests);

end.
