unit Atlas.IDE.Build.VersionInfo.Internals.Keys.Tests;

// Schlüsselliste der Versionsinformation (#790): Zerlegen und Zusammensetzen von VerInfo_Keys ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasVersionKeysTests = class
  public
    [Test]
    procedure ParsesNamesAndValues;
    [Test]
    procedure KeepsEqualSignsInValues;
    [Test]
    procedure SkipsEmptyEntries;
    [Test]
    procedure EntryWithoutEqualSignHasEmptyValue;
    [Test]
    procedure ComposeRestoresTheText;
    [Test]
    procedure LookupIgnoresCase;
    [Test]
    procedure WithValueKeepsPositionAndSpelling;
    [Test]
    procedure WithValueAppendsNewEntry;
    [Test]
    procedure WithoutRemovesOnlyThatEntry;
    [Test]
    procedure ChangesDoNotTouchTheOriginal;
    [Test]
    procedure EmptyTextIsEmptyList;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.VersionInfo.Internals.Keys;

const
  cText = 'CompanyName=ACME;FileDescription=Main app;FileVersion=1.0.0.0;ProductName=App';

procedure TAtlasVersionKeysTests.ParsesNamesAndValues;
var
  mList: TAtlasVersionKeyList;
  mValue: string;
begin
  mList := TAtlasVersionKeyList.Parse(cText);
  Assert.AreEqual(4, Integer(mList.Count));
  Assert.AreEqual('CompanyName', mList.Names[0]);
  Assert.AreEqual('ACME', mList.Values[0]);
  Assert.IsTrue(mList.TryGet('FileDescription', mValue));
  Assert.AreEqual('Main app', mValue);
end;

procedure TAtlasVersionKeysTests.KeepsEqualSignsInValues;
var
  mList: TAtlasVersionKeyList;
begin
  mList := TAtlasVersionKeyList.Parse('Comments=a=b;ProductName=App');
  Assert.AreEqual('a=b', mList.Values[0]);
  Assert.AreEqual('Comments=a=b;ProductName=App', mList.Compose);
end;

procedure TAtlasVersionKeysTests.SkipsEmptyEntries;
var
  mList: TAtlasVersionKeyList;
begin
  mList := TAtlasVersionKeyList.Parse(';;CompanyName=ACME;; ;ProductName=App;');
  Assert.AreEqual(2, Integer(mList.Count));
  Assert.AreEqual('CompanyName=ACME;ProductName=App', mList.Compose);
end;

procedure TAtlasVersionKeysTests.EntryWithoutEqualSignHasEmptyValue;
var
  mList: TAtlasVersionKeyList;
begin
  mList := TAtlasVersionKeyList.Parse('InternalName;CompanyName=ACME');
  Assert.AreEqual('InternalName', mList.Names[0]);
  Assert.AreEqual('', mList.Values[0]);
  Assert.AreEqual('InternalName=;CompanyName=ACME', mList.Compose);
end;

procedure TAtlasVersionKeysTests.ComposeRestoresTheText;
begin
  Assert.AreEqual(cText, TAtlasVersionKeyList.Parse(cText).Compose);
end;

procedure TAtlasVersionKeysTests.LookupIgnoresCase;
var
  mList: TAtlasVersionKeyList;
  mValue: string;
begin
  mList := TAtlasVersionKeyList.Parse(cText);
  Assert.AreEqual(1, mList.IndexOf('filedescription'));
  Assert.IsTrue(mList.TryGet('COMPANYNAME', mValue));
  Assert.AreEqual('ACME', mValue);
  Assert.IsFalse(mList.TryGet('Missing', mValue));
  Assert.AreEqual('', mValue);
end;

procedure TAtlasVersionKeysTests.WithValueKeepsPositionAndSpelling;
var
  mList: TAtlasVersionKeyList;
begin
  mList := TAtlasVersionKeyList.Parse(cText).WithValue('companyname', 'Beta');
  Assert.AreEqual('CompanyName=Beta;FileDescription=Main app;FileVersion=1.0.0.0;ProductName=App', mList.Compose);
end;

procedure TAtlasVersionKeysTests.WithValueAppendsNewEntry;
var
  mList: TAtlasVersionKeyList;
begin
  mList := TAtlasVersionKeyList.Parse('CompanyName=ACME').WithValue('Comments', 'Hello');
  Assert.AreEqual('CompanyName=ACME;Comments=Hello', mList.Compose);
end;

procedure TAtlasVersionKeysTests.WithoutRemovesOnlyThatEntry;
var
  mList: TAtlasVersionKeyList;
begin
  mList := TAtlasVersionKeyList.Parse(cText).Without('FileVersion');
  Assert.AreEqual('CompanyName=ACME;FileDescription=Main app;ProductName=App', mList.Compose);
  Assert.AreEqual(-1, mList.IndexOf('FileVersion'));
end;

procedure TAtlasVersionKeysTests.ChangesDoNotTouchTheOriginal;
var
  mOriginal, mChanged: TAtlasVersionKeyList;
begin
  mOriginal := TAtlasVersionKeyList.Parse(cText);
  mChanged := mOriginal.WithValue('CompanyName', 'Beta');
  mChanged := mChanged.Without('ProductName');
  Assert.AreEqual(cText, mOriginal.Compose);
  mOriginal := mOriginal.WithValue('CompanyName', 'Gamma');
  Assert.AreEqual('CompanyName=Gamma;FileDescription=Main app;FileVersion=1.0.0.0;ProductName=App',
    mOriginal.Compose);
end;

procedure TAtlasVersionKeysTests.EmptyTextIsEmptyList;
var
  mList: TAtlasVersionKeyList;
begin
  mList := TAtlasVersionKeyList.Parse('');
  Assert.AreEqual(0, Integer(mList.Count));
  Assert.AreEqual('', mList.Compose);
end;

end.
