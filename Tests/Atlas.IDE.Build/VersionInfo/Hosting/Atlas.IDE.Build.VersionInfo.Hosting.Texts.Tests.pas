unit Atlas.IDE.Build.VersionInfo.Hosting.Texts.Tests;

// Texte: Fenster „Versionsinfo“ (#790). Jede Id in beiden Sprachen, gleiche Platzhalter; die Sprache folgt Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasVersionInfoTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Texte mit Platzhaltern (%s, %d) bleiben nach Format lesbar.</summary>
    [Test]
    procedure PlaceholdersFormat;
    /// <summary>Zeilen und Spalten heißen in Worten; Schlüssel von VerInfo_Keys bleiben, wie sie sind.</summary>
    [Test]
    procedure LabelsNameRowsAndColumns;
    /// <summary>Der Text über einer Zelle nennt Eintrag, Spalte, Herkunft und Abweichung.</summary>
    [Test]
    procedure CellHintNamesValueAndOrigin;
  end;

implementation

uses
  Atlas.IDE.Build.VersionInfo.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Build.VersionInfo.Hosting.Texts;

{ TAtlasVersionInfoTextsTests }

procedure TAtlasVersionInfoTextsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasVersionInfoTextId;
  mGerman: string;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    for mId := Low(TAtlasVersionInfoTextId) to High(TAtlasVersionInfoTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasVersionInfoStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      AssertTextPair(mGerman, TAtlasVersionInfoStrings.Text(mId), Ord(mId));
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasVersionInfoTextsTests.FollowsLanguageOfBase;
var
  mId: TAtlasVersionInfoTextId;
  mGerman: string;
  mDiffers: Integer;
  mSaved: TAtlasLanguage;
begin
  // Kein eigener Sprachschalter: Ein Wechsel in Base gilt sofort auch für die Texte des Moduls.
  mSaved := TAtlasStrings.Language;
  mDiffers := 0;
  try
    for mId := Low(TAtlasVersionInfoTextId) to High(TAtlasVersionInfoTextId) do
    begin
      TAtlasStrings.Language := TAtlasLanguage.German;
      mGerman := TAtlasVersionInfoStrings.Text(mId);
      TAtlasStrings.Language := TAtlasLanguage.English;
      if mGerman <> TAtlasVersionInfoStrings.Text(mId) then
      begin
        Inc(mDiffers);
      end;
    end;
  finally
    TAtlasStrings.Language := mSaved;
  end;
  Assert.IsTrue(mDiffers > 0, 'kein Text folgt der Sprache von Base');
end;

procedure TAtlasVersionInfoTextsTests.PlaceholdersFormat;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('10 entries, 2 differ.', TAtlasVersionInfoStrings.Fmt(TAtlasVersionInfoTextId.Summary,
      [10, 2]));
    Assert.AreEqual('Version info: App', TAtlasVersionInfoStrings.Fmt(TAtlasVersionInfoTextId.Title, ['App']));
    Assert.AreEqual('Version info: build number of App increased to 7.',
      TAtlasVersionInfoStrings.Fmt(TAtlasVersionInfoTextId.Incremented, ['App', 7]));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasVersionInfoTextsTests.LabelsNameRowsAndColumns;
var
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    Assert.AreEqual('Major version', TAtlasVersionInfoStrings.RowLabel('VerInfo_MajorVer'));
    Assert.AreEqual('Include version info', TAtlasVersionInfoStrings.RowLabel('verinfo_includeverinfo'));
    Assert.AreEqual('CompanyName', TAtlasVersionInfoStrings.RowLabel('CompanyName'));
    Assert.AreEqual('Base', TAtlasVersionInfoStrings.ColumnCaption(TAtlasVersionSite.Make(True, '', '')));
    Assert.AreEqual('Base / Win32', TAtlasVersionInfoStrings.ColumnCaption(TAtlasVersionSite.Make(True, '', 'Win32')));
    Assert.AreEqual('Release / Win64',
      TAtlasVersionInfoStrings.ColumnCaption(TAtlasVersionSite.Make(False, 'Release', 'Win64')));
    Assert.AreEqual('Debug', TAtlasVersionInfoStrings.ColumnCaption(TAtlasVersionSite.Make(False, 'Debug', '')));
    TAtlasStrings.Language := TAtlasLanguage.German;
    Assert.AreEqual('Hauptversion', TAtlasVersionInfoStrings.RowLabel('VerInfo_MajorVer'));
    Assert.AreEqual('Basis', TAtlasVersionInfoStrings.ColumnCaption(TAtlasVersionSite.Make(True, '', '')));
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

procedure TAtlasVersionInfoTextsTests.CellHintNamesValueAndOrigin;
var
  mCell: TAtlasVersionCell;
  mSaved: TAtlasLanguage;
begin
  mSaved := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.English;
    mCell := Default(TAtlasVersionCell);
    Assert.Contains(TAtlasVersionInfoStrings.CellHint('Build', 'Release / Win32', mCell), 'Not set');
    mCell.Present := True;
    mCell.Value := '9';
    Assert.Contains(TAtlasVersionInfoStrings.CellHint('Build', 'Release / Win32', mCell), 'Inherited: 9');
    mCell.Own := True;
    mCell.Differs := True;
    Assert.Contains(TAtlasVersionInfoStrings.CellHint('Build', 'Release / Win32', mCell), 'Own value: 9');
    Assert.Contains(TAtlasVersionInfoStrings.CellHint('Build', 'Release / Win32', mCell), 'Differs from the base');
    Assert.Contains(TAtlasVersionInfoStrings.CellHint('Build', 'Release / Win32', mCell), 'Build in Release / Win32');
  finally
    TAtlasStrings.Language := mSaved;
  end;
end;

end.
