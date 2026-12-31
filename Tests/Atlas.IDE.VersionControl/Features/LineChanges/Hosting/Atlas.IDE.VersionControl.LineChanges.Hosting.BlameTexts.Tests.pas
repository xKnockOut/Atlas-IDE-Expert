/// <summary>Tests für Randanzeige und Hover der Zeilenhistorie (#507, #1275, #2588).</summary>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.BlameTexts.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Tests.LineWatchFake;

type
  /// <summary>Tests von TAtlasLineBlameTexts mit einem Stand über nachgestellter Arbeitskopie.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLineBlameTextsTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Umgebung des Stands.</summary>
    FFake: TFakeLineWatch;
  public
    /// <summary>Deutsche Texte.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stellt die Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Autor, Alter, Anhang und Betreff; nicht gespeicherte und nicht übernommene Zeilen sagen es.</summary>
    [Test]
    procedure CaptionPerLine;
    /// <summary>Ohne blame keine Randanzeige; der Anhang wird dann nicht gefragt.</summary>
    [Test]
    procedure NoCaptionWithoutBlame;
    /// <summary>Hover mit Revision im Titel; nach der Antwort der Commit hinter dem Merge und ein Hinweis.</summary>
    [Test]
    procedure HoverNamesTheSkippedMerge;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch,
  Atlas.IDE.VersionControl.LineChanges.Hosting.BlameTexts;

{ TAtlasLineBlameTextsTests }

procedure TAtlasLineBlameTextsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FFake := TFakeLineWatch.Create;
end;

procedure TAtlasLineBlameTextsTests.TearDown;
begin
  FreeAndNil(FFake);
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasLineBlameTextsTests.CaptionPerLine;
var
  mWatch: IAtlasLineWatch;
  mSuffix: TFunc<string, string>;
  mEntry: Integer;
  mUnsaved: Boolean;
  mCaption: string;
begin
  mWatch := FFake.Ready;
  mSuffix :=
    function(AMessage: string): string
    begin
      Result := ' [' + AMessage + ']';
    end;
  mCaption := TAtlasLineBlameTexts.Caption(mWatch, 0, mSuffix, mEntry, mUnsaved);
  Assert.StartsWith('Eva, ', mCaption);
  Assert.EndsWith(' [Anfang] · Anfang', mCaption);
  Assert.AreEqual(0, mEntry);
  Assert.EndsWith(' · Anfang', TAtlasLineBlameTexts.Caption(mWatch, 0, nil, mEntry, mUnsaved));
  Assert.AreEqual('Noch nicht gespeichert', TAtlasLineBlameTexts.Caption(mWatch, 1, mSuffix, mEntry, mUnsaved));
  Assert.IsTrue(mUnsaved);
  Assert.AreEqual('Noch nicht übernommen', TAtlasLineBlameTexts.Caption(mWatch, 2, mSuffix, mEntry, mUnsaved));
end;

procedure TAtlasLineBlameTextsTests.NoCaptionWithoutBlame;
var
  mWatch: IAtlasLineWatch;
  mAsked: Boolean;
  mSuffix: TFunc<string, string>;
  mEntry: Integer;
  mUnsaved: Boolean;
begin
  mWatch := FFake.NewWatch;
  mAsked := False;
  mSuffix :=
    function(AMessage: string): string
    begin
      mAsked := True;
      Result := '';
    end;
  Assert.AreEqual('', TAtlasLineBlameTexts.Caption(mWatch, 0, mSuffix, mEntry, mUnsaved));
  Assert.IsFalse(mAsked);
  Assert.AreEqual(-1, mEntry);
end;

procedure TAtlasLineBlameTextsTests.HoverNamesTheSkippedMerge;
var
  mWatch: IAtlasLineWatch;
  mHover: TAtlasLineHover;
begin
  FFake.Origin.Revision := 'dead1';
  FFake.Origin.Author := 'Udo';
  FFake.Origin.Message := 'Ursprung'#10'mehr';
  FFake.Origin.Merge := 'beef2';
  mWatch := FFake.Ready;
  mHover := TAtlasLineBlameTexts.Hover(mWatch, 0, 0, nil);
  Assert.AreEqual('Commit abc1', mHover.Title);
  Assert.AreEqual('Anfang', mHover.Message);
  Assert.StartsWith('Autor: Eva', mHover.Text);
  Assert.EndsWith('Anfang', mHover.Text);
  FFake.StepAll;
  mHover := TAtlasLineBlameTexts.Hover(mWatch, 0, 0, nil);
  Assert.AreEqual('Commit dead1', mHover.Title);
  Assert.AreEqual('dead1', mHover.Entry.Revision);
  Assert.AreEqual('Ursprung'#10'mehr', mHover.Message);
  Assert.EndsWith('Ursprung'#10#10'Merge beef2 übersprungen', mHover.Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLineBlameTextsTests);

end.
