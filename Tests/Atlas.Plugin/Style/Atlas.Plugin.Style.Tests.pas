unit Atlas.Plugin.Style.Tests;

// Tests für Farben, Palette, Syntaxfärbung und Darstellung der Einträge (#411, #420, #421).

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Style.Palette;

type
  [TestFixture]
  TAtlasColorTests = class
  public
    [Test]
    procedure HexRoundTrip;
    [Test]
    procedure RejectsInvalidHex;
    [Test]
    procedure TryFromHexWithoutException;
    [Test]
    procedure MixesLikeTranslucentLayer;
    [Test]
    procedure ContrastOfBlackAndWhiteIs21;
    [Test]
    procedure HslRoundTripInEverySector;
    [Test]
    procedure HslRoundTripAndLighten;
    [Test]
    procedure DetectsDarkBackgrounds;
    [Test]
    procedure DeltaE2000MatchesReference;
  end;

  [TestFixture]
  TAtlasPaletteTests = class
  private
    procedure CheckContrast(const AColors: TAtlasColors; const AMode: string);
    procedure CheckPairs(const AColors: TAtlasColors; const AMode: string; const ABackgrounds,
      ATexts: array of string);
  public
    [Test]
    procedure LightRolesMeetContrast;
    [Test]
    procedure DarkRolesMeetContrast;
    [Test]
    procedure AccentIsGreekBlue;
    [Test]
    procedure BadgeKindsDifferInLightness;
    [Test]
    procedure ChoosesModeByBackground;
    [Test]
    procedure LightPairsStandOut;
    [Test]
    procedure DarkPairsStandOut;
    /// <summary>#451: sechs unterscheidbare Platzhalterfarben, keine wie die Fehlerfarbe.</summary>
    [Test]
    procedure PlaceholderColorsDiffer;
    [Test]
    procedure InlayHintColorsMixFromBackground;
    [Test]
    procedure ChromeColorsFollowTheIdeToolbar;
  end;

  [TestFixture]
  TAtlasWrapTests = class
  private
    function Cum(const AText: string): TArray<Integer>;
  public
    [Test]
    procedure WrapFitsOneLine;
    [Test]
    procedure WrapBreaksAtSpace;
    [Test]
    procedure WrapIndentNarrowsFollowLines;
    [Test]
    procedure WrapLongWordStandsAlone;
    [Test]
    procedure WrapEmptyText;
  end;

  [TestFixture]
  TAtlasScalingTests = class
  public
    [Test]
    procedure NormalCaretIsNoZoom;
    [Test]
    procedure LargerCaretIsZoom;
    [Test]
    procedure ClampsAndIgnoresInvalidValues;
    [Test]
    procedure ToDeviceScalesLogicalPixels;
  end;

  [TestFixture]
  TAtlasSyntaxTests = class
  public
    [Test]
    procedure ColorsKeywordsAndStrings;
    [Test]
    procedure TokensCoverWholeText;
    [Test]
    procedure NameAfterDotIsNoKeyword;
    [Test]
    procedure FindsDefaultValues;
    [Test]
    procedure ParenStarIsComment;
    [Test]
    procedure CommentsSpanLines;
  end;

  [TestFixture]
  TAtlasPresentationTests = class
  public
    [Test]
    procedure BadgesFollowKind;
    [Test]
    procedure MethodBadgeFollowsSignature;
    [Test]
    procedure AttributeBadge;
    [Test]
    procedure MethodRefTag;
    [Test]
    procedure WithOriginAndShadowTags;
    [Test]
    procedure UnreachableExceptionTag;
    [Test]
    procedure MissingUnitBecomesTag;
    [Test]
    procedure UnitDetailIsFileName;
    [Test]
    procedure DeprecatedAndConstructorTags;
    [Test]
    procedure ScopeTagsNameOrigin;
    [Test]
    procedure HighlightsPrefixWordStartsSubstringSubsequence;
    [Test]
    procedure NoHighlightsWithoutMatch;
  end;

implementation

uses
  Atlas.Plugin.Style.Color,
  System.SysUtils,
  System.Math,
  System.Types,
  Atlas.Plugin.Style.Syntax,
  Atlas.Plugin.Style.Wrap,
  Atlas.Plugin.Style.Scaling,
  Atlas.Plugin.Completion.Contract,
  Atlas.Plugin.Completion.Presentation;

function Positions(const AValues: TArray<Integer>): string;
var
  mValue: Integer;
begin
  Result := '';
  for mValue in AValues do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mValue.ToString;
  end;
end;

function Item(const AName: string; AKind: TAtlasItemKind; const ASignature: string): TAtlasCompletionItem; overload;
begin
  Result := Default(TAtlasCompletionItem);
  Result.Name := AName;
  Result.Kind := AKind;
  Result.Signature := ASignature;
  Result.UnitUsed := True;
end;

function Item(const AName: string; AKind: TAtlasItemKind): TAtlasCompletionItem; overload;
begin
  Result := Item(AName, AKind, '');
end;

{ TAtlasColorTests }

procedure TAtlasColorTests.HexRoundTrip;
var
  mColor: TAtlasColor;
begin
  mColor := TAtlasColorMath.FromHex('#0D5EAF');
  Assert.AreEqual(Integer($0D), Integer(TAtlasColorMath.Red(mColor)));
  Assert.AreEqual(Integer($5E), Integer(TAtlasColorMath.Green(mColor)));
  Assert.AreEqual(Integer($AF), Integer(TAtlasColorMath.Blue(mColor)));
  // Format von TColor: $00BBGGRR.
  Assert.AreEqual(Cardinal($00AF5E0D), Cardinal(mColor));
  Assert.AreEqual('#0D5EAF', TAtlasColorMath.ToHex(mColor));
end;

procedure TAtlasColorTests.RejectsInvalidHex;
begin
  Assert.WillRaise(
    procedure
    begin
      TAtlasColorMath.FromHex('0D5EAF');
    end, EConvertError);
  Assert.WillRaise(
    procedure
    begin
      TAtlasColorMath.FromHex('#0D5EAG');
    end, EConvertError);
end;

procedure TAtlasColorTests.TryFromHexWithoutException;
var
  mColor: TAtlasColor;
begin
  Assert.IsTrue(TAtlasColorMath.TryFromHex('#0D5EAF', mColor));
  Assert.AreEqual('#0D5EAF', TAtlasColorMath.ToHex(mColor));
  Assert.IsFalse(TAtlasColorMath.TryFromHex('', mColor), 'leer');
  Assert.IsFalse(TAtlasColorMath.TryFromHex('0D5EAF', mColor), 'ohne #');
  Assert.IsFalse(TAtlasColorMath.TryFromHex('#0D5EAG', mColor), 'keine Hexziffer');
  Assert.AreEqual(0, Integer(mColor), 'ungültig ergibt 0');
end;

procedure TAtlasColorTests.MixesLikeTranslucentLayer;
var
  mMixed: TAtlasColor;
begin
  // rgba(13,94,175,.12) über Weiß wie im Entwurf.
  mMixed := TAtlasColorMath.Mix(TAtlasColorMath.FromHex('#0D5EAF'), TAtlasColorMath.FromHex('#FFFFFF'), 0.12);
  Assert.AreEqual('#E2ECF5', TAtlasColorMath.ToHex(mMixed));
  Assert.AreEqual('#FFFFFF', TAtlasColorMath.ToHex(TAtlasColorMath.Mix(0, TAtlasColorMath.FromHex('#FFFFFF'), 0)));
  Assert.AreEqual('#000000', TAtlasColorMath.ToHex(TAtlasColorMath.Mix(0, TAtlasColorMath.FromHex('#FFFFFF'), 1)));
end;

procedure TAtlasColorTests.ContrastOfBlackAndWhiteIs21;
begin
  Assert.AreEqual(21.0, TAtlasColorMath.Contrast(TAtlasColorMath.FromHex('#000000'),
    TAtlasColorMath.FromHex('#FFFFFF')), 0.001);
  Assert.AreEqual(1.0, TAtlasColorMath.Contrast(TAtlasColorMath.FromHex('#777777'),
    TAtlasColorMath.FromHex('#777777')), 0.001);
  // Bekannter Wert: #767676 auf Weiß ist knapp 4,5 : 1.
  Assert.AreEqual(4.54, TAtlasColorMath.Contrast(TAtlasColorMath.FromHex('#767676'),
    TAtlasColorMath.FromHex('#FFFFFF')), 0.01);
end;

procedure TAtlasColorTests.HslRoundTripInEverySector;
var
  mHex: string;
begin
  // Je ein Farbton in jedem Sechstel des Farbkreises: Rot→Gelb, Gelb→Grün, …, Magenta→Rot.
  for mHex in ['#FF8000', '#80FF00', '#00FF80', '#0080FF', '#8000FF', '#FF0080'] do
  begin
    Assert.AreEqual(mHex, TAtlasColorMath.ToHex(TAtlasHSL.FromColor(TAtlasColorMath.FromHex(mHex)).ToColor), mHex);
  end;
end;

procedure TAtlasColorTests.HslRoundTripAndLighten;
var
  mHex: string;
  mHSL: TAtlasHSL;
begin
  for mHex in ['#0D5EAF', '#1B2230', '#FCEBDD', '#000000', '#FFFFFF', '#24634B'] do
  begin
    Assert.AreEqual(mHex, TAtlasColorMath.ToHex(TAtlasHSL.FromColor(TAtlasColorMath.FromHex(mHex)).ToColor), mHex);
  end;
  mHSL := TAtlasHSL.FromColor(TAtlasColorMath.FromHex('#0D5EAF'));
  Assert.AreEqual(210.0, mHSL.H, 1.0);
  Assert.IsTrue(TAtlasColorMath.Luminance(TAtlasColorMath.Lighten(TAtlasColorMath.FromHex('#0D5EAF'), 0.2)) >
    TAtlasColorMath.Luminance(TAtlasColorMath.FromHex('#0D5EAF')));
  Assert.IsTrue(TAtlasColorMath.Luminance(TAtlasColorMath.Darken(TAtlasColorMath.FromHex('#0D5EAF'), 0.2)) <
    TAtlasColorMath.Luminance(TAtlasColorMath.FromHex('#0D5EAF')));
end;

procedure TAtlasColorTests.DetectsDarkBackgrounds;
begin
  Assert.IsTrue(TAtlasColorMath.IsDark(TAtlasColorMath.FromHex('#1E1E1E')));
  Assert.IsTrue(TAtlasColorMath.IsDark(TAtlasColorMath.FromHex('#2B2B2B')));
  Assert.IsFalse(TAtlasColorMath.IsDark(TAtlasColorMath.FromHex('#FFFFFF')));
  // "Mountain Mist" der IDE: hellgrau.
  Assert.IsFalse(TAtlasColorMath.IsDark(TAtlasColorMath.FromHex('#E8E8EC')));
end;

procedure TAtlasColorTests.DeltaE2000MatchesReference;
begin
  // Prüfdaten von Sharma, Wu und Dalal (2005), Paare 1, 3, 7 und 17.
  Assert.AreEqual(2.0425, TAtlasColorMath.DeltaE2000(TAtlasLab.Create(50, 2.6772, -79.7751),
    TAtlasLab.Create(50, 0, -82.7485)), 0.0001);
  Assert.AreEqual(1.0, TAtlasColorMath.DeltaE2000(TAtlasLab.Create(50, -1.3802, -84.2814),
    TAtlasLab.Create(50, 0, -82.7485)), 0.0001);
  Assert.AreEqual(1.2644, TAtlasColorMath.DeltaE2000(TAtlasLab.Create(60.2574, -34.0099, 36.2677),
    TAtlasLab.Create(60.4626, -34.1751, 39.4387)), 0.0001);
  Assert.AreEqual(27.1492, TAtlasColorMath.DeltaE2000(TAtlasLab.Create(50, 2.5, 0),
    TAtlasLab.Create(73, 25, -18)), 0.0001);
  Assert.AreEqual(100.0, TAtlasColorMath.DeltaE2000(TAtlasColorMath.FromHex('#000000'),
    TAtlasColorMath.FromHex('#FFFFFF')), 0.01);
end;

{ TAtlasPaletteTests }

procedure TAtlasPaletteTests.CheckContrast(const AColors: TAtlasColors; const AMode: string);

  procedure Pair(const AName: string; AFront, ABack: TAtlasColor);
  var
    mRatio: Double;
  begin
    mRatio := TAtlasColorMath.Contrast(AFront, ABack);
    Assert.IsTrue(mRatio >= 4.5, Format('%s %s: %s auf %s nur %.2f : 1', [AMode, AName,
      TAtlasColorMath.ToHex(AFront), TAtlasColorMath.ToHex(ABack), mRatio]));
  end;

var
  mKind: TAtlasBadgeKind;
  mIndex: Integer;
begin
  Pair('Text', AColors.Text, AColors.Surface);
  Pair('Text auf Auswahl', AColors.Text, AColors.Selection);
  Pair('Text auf Gutter', AColors.Text, AColors.Gutter);
  Pair('Gedämpft', AColors.Muted, AColors.Surface);
  Pair('Gedämpft auf Gutter', AColors.Muted, AColors.Gutter);
  Pair('Gedämpft auf Auswahl', AColors.Muted, AColors.Selection);
  Pair('Akzent', AColors.Accent, AColors.Surface);
  Pair('Akzent auf Auswahl', AColors.Accent, AColors.Selection);
  Pair('Akzent auf Akzentfläche', AColors.Accent, AColors.AccentSoft);
  Pair('Akzent auf Gutter', AColors.Accent, AColors.Gutter);
  Pair('Schlüsselwort', AColors.Keyword, AColors.Surface);
  Pair('String', AColors.StringLiteral, AColors.Surface);
  Pair('Hinzufügen', AColors.Add, AColors.Surface);
  Pair('Hinzufügen auf Auswahl', AColors.Add, AColors.Selection);
  Pair('Warnung', AColors.Warn, AColors.Surface);
  Pair('Warnung auf Gutter', AColors.Warn, AColors.Gutter);
  Pair('Warnung auf Warnfläche', AColors.Warn, AColors.WarnSoft);
  Pair('Fehler', AColors.Error, AColors.Surface);
  // Klammer- und Blockpaare (#514): jede Tiefe lesbar.
  for mIndex := 0 to High(AColors.Pairs) do
  begin
    Pair('Paar ' + IntToStr(mIndex), AColors.Pairs[mIndex], AColors.Surface);
  end;
  Pair('Fehler auf Fehlerfläche', AColors.Error, AColors.ErrorSoft);
  Pair('Fehler auf Gutter', AColors.Error, AColors.Gutter);
  for mKind := Low(TAtlasBadgeKind) to High(TAtlasBadgeKind) do
  begin
    Pair('Badge ' + Ord(mKind).ToString, AColors.Badges[mKind].Text, AColors.Badges[mKind].Background);
  end;
end;

procedure TAtlasPaletteTests.CheckPairs(const AColors: TAtlasColors; const AMode: string; const ABackgrounds,
  ATexts: array of string);
var
  mIndex: Integer;
  mPair, mOther: TAtlasColor;
  mHex: string;
  mName: string;

  procedure CheckText(AText: TAtlasColor);
  begin
    Assert.IsTrue((TAtlasColorMath.Contrast(mPair, AText) >= 1.8) or
      (TAtlasColorMath.DeltaE2000(mPair, AText) >= 30), mName + ' gegen Text ' + TAtlasColorMath.ToHex(AText));
  end;

begin
  // Regeln aus #653: lesbar auf dem Hintergrund, vom normalen Text und von der Nachbartiefe verschieden.
  for mIndex := 0 to High(AColors.Pairs) do
  begin
    mPair := AColors.Pairs[mIndex];
    mName := Format('%s Paar %d (%s)', [AMode, mIndex, TAtlasColorMath.ToHex(mPair)]);
    for mHex in ABackgrounds do
    begin
      Assert.IsTrue(TAtlasColorMath.Contrast(mPair, TAtlasColorMath.FromHex(mHex)) >= 4.5,
        mName + ' auf ' + mHex);
    end;
    Assert.IsTrue(TAtlasColorMath.Contrast(mPair, AColors.Surface) >= 4.5, mName + ' auf Surface');
    for mHex in ATexts do
    begin
      CheckText(TAtlasColorMath.FromHex(mHex));
    end;
    CheckText(AColors.Text);
    mOther := AColors.Pairs[(mIndex + 1) mod Length(AColors.Pairs)];
    Assert.IsTrue(TAtlasColorMath.DeltaE2000(mPair, mOther) >= 20, mName + ' gegen die nächste Tiefe');
    // Unpaarige erkennt man am roten Grund, nicht an der Schriftfarbe: Paarfarben dürfen rot sein.
  end;
end;

procedure TAtlasPaletteTests.LightRolesMeetContrast;
begin
  CheckContrast(TAtlasColors.Light, 'Hell');
end;

procedure TAtlasPaletteTests.DarkRolesMeetContrast;
begin
  CheckContrast(TAtlasColors.Dark, 'Dunkel');
end;

procedure TAtlasPaletteTests.AccentIsGreekBlue;
begin
  Assert.AreEqual('#0D5EAF', TAtlasColorMath.ToHex(TAtlasColors.Light.Accent));
  Assert.AreEqual('#5B9BE6', TAtlasColorMath.ToHex(TAtlasColors.Dark.Accent));
end;

procedure TAtlasPaletteTests.BadgeKindsDifferInLightness;

  procedure Check(const AColors: TAtlasColors; const AMode: string);
  begin
    // Funktion und Typ teilen den Farbton, unterscheiden sich aber in der Helligkeit (#421).
    Assert.IsTrue(TAtlasColorMath.Contrast(AColors.Badges[TAtlasBadgeKind.Function_].Background,
      AColors.Badges[TAtlasBadgeKind.Type_].Background) >= 1.15, AMode);
    Assert.AreNotEqual(Cardinal(AColors.Badges[TAtlasBadgeKind.Function_].Background),
      Cardinal(AColors.Badges[TAtlasBadgeKind.Procedure_].Background), AMode);
  end;

begin
  Check(TAtlasColors.Light, 'Hell');
  Check(TAtlasColors.Dark, 'Dunkel');
end;

procedure TAtlasPaletteTests.ChoosesModeByBackground;
begin
  Assert.IsTrue(TAtlasColors.ForBackground(TAtlasColorMath.FromHex('#1E1E1E')).IsDark);
  Assert.IsFalse(TAtlasColors.ForBackground(TAtlasColorMath.FromHex('#FFFFFF')).IsDark);
  Assert.IsTrue(TAtlasColors.Dark.IsDark);
  Assert.IsFalse(TAtlasColors.Light.IsDark);
end;

procedure TAtlasPaletteTests.LightPairsStandOut;
begin
  // Editor hell: weißer Hintergrund, schwarzer Text, dunkelblaue Schlüsselwörter.
  CheckPairs(TAtlasColors.Light, 'Hell', ['#FFFFFF'], ['#000000', '#000080']);
end;

procedure TAtlasPaletteTests.DarkPairsStandOut;
begin
  // Editor dunkel: Hintergrund und Text des dunklen Schemas der IDE.
  CheckPairs(TAtlasColors.Dark, 'Dunkel', ['#1E1E1E', '#2B2B2B'], ['#D4D4D4', '#FFFFFF']);
end;

procedure TAtlasPaletteTests.PlaceholderColorsDiffer;

  procedure Check(const AColors: TAtlasColors; const AMode: string);
  var
    mIndex, mOther: Integer;
  begin
    for mIndex := 0 to High(AColors.Placeholders) do
    begin
      Assert.IsTrue(TAtlasColorMath.DeltaE2000(AColors.Placeholders[mIndex], AColors.Error) >= 20,
        Format('%s Platzhalter %d gegen Fehler', [AMode, mIndex]));
      for mOther := mIndex + 1 to High(AColors.Placeholders) do
      begin
        Assert.IsTrue(TAtlasColorMath.DeltaE2000(AColors.Placeholders[mIndex], AColors.Placeholders[mOther]) >= 15,
          Format('%s Platzhalter %d gegen %d', [AMode, mIndex, mOther]));
      end;
    end;
  end;

begin
  Check(TAtlasColors.Light, 'Hell');
  Check(TAtlasColors.Dark, 'Dunkel');
end;

{ TAtlasScalingTests }

procedure TAtlasScalingTests.NormalCaretIsNoZoom;
begin
  // Caret so hoch wie der Text oder mit Zeilenabstand: 100 %.
  Assert.AreEqual(1.0, TAtlasScaling.ZoomFromCaret(15, 15), 0.001);
  Assert.AreEqual(1.0, TAtlasScaling.ZoomFromCaret(17, 15), 0.001);
  Assert.AreEqual(1.0, TAtlasScaling.ZoomFromCaret(14, 15), 0.001);
end;

procedure TAtlasScalingTests.LargerCaretIsZoom;
begin
  // 150 % mit Zeilenabstand von einem Achtel: Caret 1,5 × 1,125 × Text.
  Assert.AreEqual(1.5, TAtlasScaling.ZoomFromCaret(Round(15 * 1.5 * 1.125), 15), 0.05);
  Assert.AreEqual(2.0, TAtlasScaling.ZoomFromCaret(Round(15 * 2 * 1.125), 15), 0.05);
  // Verkleinert.
  Assert.AreEqual(0.6, TAtlasScaling.ZoomFromCaret(9, 15), 0.01);
end;

procedure TAtlasScalingTests.ClampsAndIgnoresInvalidValues;
begin
  Assert.AreEqual(1.0, TAtlasScaling.ZoomFromCaret(0, 15), 0.001);
  Assert.AreEqual(1.0, TAtlasScaling.ZoomFromCaret(15, 0), 0.001);
  Assert.AreEqual(TAtlasScaling.cMaxZoom, TAtlasScaling.ZoomFromCaret(500, 10), 0.001);
  Assert.AreEqual(TAtlasScaling.cMinZoom, TAtlasScaling.ZoomFromCaret(2, 15), 0.001);
end;

procedure TAtlasScalingTests.ToDeviceScalesLogicalPixels;
begin
  // #2063: Spaltenbreiten in 96 dpi; 150 % und 125 % kaufmännisch gerundet.
  Assert.AreEqual(150, TAtlasScaling.ToDevice(100, 144));
  Assert.AreEqual(125, TAtlasScaling.ToDevice(100, 120));
  Assert.AreEqual(13, TAtlasScaling.ToDevice(10, 120));
  Assert.AreEqual(100, TAtlasScaling.ToDevice(100, 96));
  // Ohne Pixeldichte unverändert, Sonderbreiten (LVSCW_AUTOSIZE = -1) nie skaliert.
  Assert.AreEqual(100, TAtlasScaling.ToDevice(100, 0));
  Assert.AreEqual(-1, TAtlasScaling.ToDevice(-1, 144));
  Assert.AreEqual(0, TAtlasScaling.ToDevice(0, 144));
end;

{ TAtlasSyntaxTests }

function Describe(const AText: string): string;
var
  mToken: TAtlasToken;
const
  cNames: array[TAtlasTokenKind] of string = ('p', 'k', 's', 'c', 'n');
begin
  Result := '';
  for mToken in TAtlasSyntax.Tokens(AText) do
  begin
    Result := Result + cNames[mToken.Kind] + ':' + Copy(AText, mToken.Start + 1, mToken.Stop - mToken.Start) + '|';
  end;
end;

{ TAtlasSyntaxTests }

procedure TAtlasSyntaxTests.ColorsKeywordsAndStrings;
begin
  Assert.AreEqual('k:function|p: Add(|k:const|p: S: |k:string|p:): Integer|',
    Describe('function Add(const S: string): Integer'));
  Assert.AreEqual('k:procedure|p: Log(Msg: |k:string|p: = |s:''x''|p:; Level: Integer = |n:1|p:)|',
    Describe('procedure Log(Msg: string = ''x''; Level: Integer = 1)'));
  Assert.AreEqual('k:property|p: Count: Integer |k:read|p: GetCount; |c:{ Anzahl }|',
    Describe('property Count: Integer read GetCount; { Anzahl }'));
end;

procedure TAtlasSyntaxTests.TokensCoverWholeText;
var
  mText: string;
  mTokens: TAtlasTokens;
  mIndex: Integer;
begin
  for mText in ['', 'x', 'function F(''unclosed', '{ offen', 'a // Rest', 'const Ä: Byte = $FF;'] do
  begin
    mTokens := TAtlasSyntax.Tokens(mText);
    if mText = '' then
    begin
      Assert.AreEqual(0, Integer(Length(mTokens)));
      Continue;
    end;
    Assert.AreEqual(0, mTokens[0].Start, mText);
    for mIndex := 1 to High(mTokens) do
    begin
      Assert.AreEqual(mTokens[mIndex - 1].Stop, mTokens[mIndex].Start, mText);
    end;
    Assert.AreEqual(Integer(Length(mText)), mTokens[High(mTokens)].Stop, mText);
  end;
end;

procedure TAtlasSyntaxTests.NameAfterDotIsNoKeyword;
begin
  Assert.AreEqual('k:constructor|p: TFoo.Create(Owner: TComponent)|',
    Describe('constructor TFoo.Create(Owner: TComponent)'));
  Assert.AreEqual('p:Stream.Read(Buffer)|', Describe('Stream.Read(Buffer)'));
end;

function Defaults(const ASignature: string): string;
var
  mRange: TPoint;
begin
  Result := '';
  for mRange in TAtlasSyntax.DefaultRanges(ASignature) do
  begin
    Result := Result + '[' + Copy(ASignature, mRange.X + 1, mRange.Y - mRange.X) + ']';
  end;
end;

procedure TAtlasSyntaxTests.FindsDefaultValues;
begin
  Assert.AreEqual('[ = 1]', Defaults('function Pos(const SubStr, Str: string; Offset: Integer = 1): Integer'));
  Assert.AreEqual('[ = ''a;b''][ = 1]', Defaults('procedure Log(Msg: string = ''a;b''; Level: Integer = 1)'));
  Assert.AreEqual('[ = nil][ = []]', Defaults('procedure P(A: TFoo = nil; B: TArray<Integer> = [])'));
  Assert.AreEqual('', Defaults('procedure X(A: array of Integer)'));
  Assert.AreEqual('', Defaults('property Items[Index: Integer]: string read Get; default;'));
end;

procedure TAtlasSyntaxTests.ParenStarIsComment;
begin
  Assert.AreEqual('k:begin|p: |c:(* alt *)|p: X|', Describe('begin (* alt *) X'));
  Assert.AreEqual('p:Add(A)|', Describe('Add(A)'));
end;

function DescribeLines(const ALines: TArray<string>): string;
var
  mLines: TArray<TAtlasTokens>;
  mLine: Integer;
  mToken: TAtlasToken;
const
  cNames: array[TAtlasTokenKind] of string = ('p', 'k', 's', 'c', 'n');
begin
  Result := '';
  mLines := TAtlasSyntax.LineTokens(ALines);
  for mLine := 0 to High(mLines) do
  begin
    for mToken in mLines[mLine] do
    begin
      Result := Result + cNames[mToken.Kind] + ':' + Copy(ALines[mLine], mToken.Start + 1, mToken.Stop - mToken.Start) +
        '|';
    end;
    Result := Result + '/';
  end;
end;

procedure TAtlasSyntaxTests.CommentsSpanLines;
begin
  Assert.AreEqual('k:begin|p: |c:{ eins|/c:zwei|/c:drei }|p: X;|/k:end|p:;|/',
    DescribeLines(['begin { eins', 'zwei', 'drei } X;', 'end;']));
  Assert.AreEqual('c:(* a|/c:*)|p: |k:if|/',
    DescribeLines(['(* a', '*) if']));
  // Im String und nach // öffnet "{" keinen Kommentar.
  Assert.AreEqual('p:S := |s:''{''|p:;|/p:X|/',
    DescribeLines(['S := ''{'';', 'X']));
  Assert.AreEqual('p:X; |c:// {|/k:end|/',
    DescribeLines(['X; // {', 'end']));
  Assert.AreEqual('/c:{|/', DescribeLines(['', '{']));
end;

{ TAtlasPresentationTests }

procedure TAtlasPresentationTests.BadgesFollowKind;
begin
  Assert.AreEqual('fn', TAtlasItemPresentation.Badge(Item('Length', TAtlasItemKind.Function_)).Code);
  Assert.AreEqual('pr', TAtlasItemPresentation.Badge(Item('Clear', TAtlasItemKind.Procedure_)).Code);
  Assert.AreEqual('pp', TAtlasItemPresentation.Badge(Item('Count', TAtlasItemKind.Property_)).Code);
  Assert.AreEqual('fd', TAtlasItemPresentation.Badge(Item('FCount', TAtlasItemKind.Field)).Code);
  Assert.AreEqual('ev', TAtlasItemPresentation.Badge(Item('OnClick', TAtlasItemKind.Event)).Code);
  Assert.AreEqual('co', TAtlasItemPresentation.Badge(Item('alClient', TAtlasItemKind.EnumMember)).Code);
  Assert.AreEqual('ty', TAtlasItemPresentation.Badge(Item('TStringList', TAtlasItemKind.Class_)).Code);
  Assert.AreEqual('va', TAtlasItemPresentation.Badge(Item('Total', TAtlasItemKind.Variable)).Code);
  Assert.AreEqual('un', TAtlasItemPresentation.Badge(Item('System.Classes', TAtlasItemKind.Unit_)).Code);
  Assert.AreEqual('sn', TAtlasItemPresentation.Badge(Item('tryf', TAtlasItemKind.Snippet)).Code);
  Assert.AreEqual('fn', TAtlasItemPresentation.Badge(Item('Create', TAtlasItemKind.Constructor_)).Code);
  Assert.AreEqual('pr', TAtlasItemPresentation.Badge(Item('Destroy', TAtlasItemKind.Destructor_)).Code);
  Assert.AreEqual<TAtlasBadgeKind>(TAtlasBadgeKind.Type_,
    TAtlasItemPresentation.Badge(Item('TStringList', TAtlasItemKind.Class_)).Kind);
end;

procedure TAtlasPresentationTests.MethodBadgeFollowsSignature;
begin
  Assert.AreEqual('pr', TAtlasItemPresentation.Badge(Item('Add', TAtlasItemKind.Method,
    'procedure Add(const S: string)')).Code);
  Assert.AreEqual('fn', TAtlasItemPresentation.Badge(Item('Add', TAtlasItemKind.Method,
    'function Add(const S: string): Integer')).Code);
  // Ohne Signatur: Funktion.
  Assert.AreEqual('fn', TAtlasItemPresentation.Badge(Item('Add', TAtlasItemKind.Method)).Code);
end;

procedure TAtlasPresentationTests.AttributeBadge;
var
  mEntry: TAtlasCompletionItem;
begin
  // Attribut nach "[" (#465): "at" statt "ty", auch bei Compiler-Attributen (Art Schlüsselwort).
  mEntry := Item('TestCase', TAtlasItemKind.Class_);
  mEntry.Attribute := True;
  Assert.AreEqual('at', TAtlasItemPresentation.Badge(mEntry).Code);
  mEntry := Item('weak', TAtlasItemKind.Keyword);
  mEntry.Attribute := True;
  Assert.AreEqual('at', TAtlasItemPresentation.Badge(mEntry).Code);
  Assert.AreEqual('ty', TAtlasItemPresentation.Badge(Item('TKunde', TAtlasItemKind.Class_)).Code);
end;

procedure TAtlasPresentationTests.MethodRefTag;
var
  mEntry: TAtlasCompletionItem;
begin
  // Gerüst einer anonymen Methode (#468): Badge "sn" der Vorlage, Tag mit dem erwarteten Typ.
  mEntry := Item('function(const Value: TCustomer): Boolean', TAtlasItemKind.Snippet);
  mEntry.MethodRef := 'TPredicate<TCustomer>';
  Assert.AreEqual('sn', TAtlasItemPresentation.Badge(mEntry).Code);
  Assert.AreEqual('TPredicate<TCustomer>', TAtlasItemPresentation.TagText(mEntry));
  Assert.AreEqual('', TAtlasItemPresentation.TagText(Item('procedure', TAtlasItemKind.Snippet)));
end;

procedure TAtlasPresentationTests.WithOriginAndShadowTags;
var
  mEntry: TAtlasCompletionItem;
  mTags: TAtlasTags;
begin
  // with-Objekt (#481): „aus …“, dann je verdecktem Namen eine Warnmarke mit Fläche.
  mEntry := Item('Name', TAtlasItemKind.Field);
  mEntry.Scope := 6;
  mEntry.WithOrigin := 'qryOrders';
  mEntry.WithShadows := ['Self.Name', 'lokale Variable Name'];
  mTags := TAtlasItemPresentation.Tags(mEntry);
  Assert.AreEqual('aus qryOrders, verdeckt Self.Name, verdeckt lokale Variable Name',
    TAtlasItemPresentation.TagText(mEntry));
  Assert.AreEqual(Ord(TAtlasTagKind.Accent), Ord(mTags[0].Kind));
  Assert.IsFalse(mTags[0].Filled);
  Assert.AreEqual(Ord(TAtlasTagKind.Warn), Ord(mTags[1].Kind));
  Assert.IsTrue(mTags[1].Filled);
  // Ohne Verdeckung nur die Herkunft.
  mEntry.WithShadows := nil;
  Assert.AreEqual('aus qryOrders', TAtlasItemPresentation.TagText(mEntry));
end;

procedure TAtlasPresentationTests.UnreachableExceptionTag;
var
  mEntry: TAtlasCompletionItem;
  mTags: TAtlasTags;
begin
  // Exception-Klassen (#483): Ein früherer Zweig fängt die Klasse schon.
  mEntry := Item('EConvertError', TAtlasItemKind.Class_);
  mEntry.Unreachable := 'Exception';
  mTags := TAtlasItemPresentation.Tags(mEntry);
  Assert.AreEqual('nie erreicht: Exception davor', TAtlasItemPresentation.TagText(mEntry));
  Assert.AreEqual(Ord(TAtlasTagKind.Warn), Ord(mTags[0].Kind));
  Assert.IsTrue(mTags[0].Filled);
  mEntry.Unreachable := '';
  Assert.AreEqual('', TAtlasItemPresentation.TagText(mEntry));
end;

procedure TAtlasPresentationTests.MissingUnitBecomesTag;
var
  mEntry: TAtlasCompletionItem;
  mEdit: TAtlasTextEdit;
  mTags: TAtlasTags;
begin
  mEntry := Item('TStringList', TAtlasItemKind.Class_, 'System.Classes (uses ergänzen)');
  mEntry.UnitUsed := False;
  Assert.AreEqual('System.Classes', TAtlasItemPresentation.MissingUnit(mEntry));
  Assert.AreEqual('', TAtlasItemPresentation.Detail(mEntry));
  mTags := TAtlasItemPresentation.Tags(mEntry);
  Assert.AreEqual(1, Integer(Length(mTags)));
  Assert.AreEqual('+ System.Classes', mTags[0].Text);
  Assert.AreEqual<TAtlasTagKind>(TAtlasTagKind.Add, mTags[0].Kind);
  // Englische Servertexte (#1458).
  mEntry := Item('TStringList', TAtlasItemKind.Class_, 'System.Classes (add to uses)');
  mEntry.UnitUsed := False;
  Assert.AreEqual('System.Classes', TAtlasItemPresentation.MissingUnit(mEntry));
  // Ohne Hinweis im Detail: aus der uses-Ergänzung.
  mEntry := Item('TStringList', TAtlasItemKind.Class_, 'TStringList');
  mEntry.UnitUsed := False;
  mEdit := Default(TAtlasTextEdit);
  mEdit.NewText := ', System.Classes';
  mEntry.AdditionalEdits := [mEdit];
  Assert.AreEqual('System.Classes', TAtlasItemPresentation.MissingUnit(mEntry));
  mEdit.NewText := sLineBreak + 'uses' + sLineBreak + '  System.Classes;';
  mEntry.AdditionalEdits := [mEdit];
  Assert.AreEqual('System.Classes', TAtlasItemPresentation.MissingUnit(mEntry));
  // Eingebunden: keine Marke.
  mEntry.UnitUsed := True;
  Assert.AreEqual('', TAtlasItemPresentation.MissingUnit(mEntry));
  Assert.AreEqual(0, Integer(Length(TAtlasItemPresentation.Tags(mEntry))));
end;

procedure TAtlasPresentationTests.UnitDetailIsFileName;
begin
  Assert.AreEqual('System.Classes.pas', TAtlasItemPresentation.Detail(Item('System.Classes', TAtlasItemKind.Unit_,
    'C:\Program Files\Embarcadero\source\rtl\common\System.Classes.pas')));
  Assert.AreEqual(': Integer', TAtlasItemPresentation.Detail(Item('Count', TAtlasItemKind.Property_, ': Integer')));
end;

procedure TAtlasPresentationTests.DeprecatedAndConstructorTags;
var
  mEntry: TAtlasCompletionItem;
  mTags: TAtlasTags;
begin
  mEntry := Item('Create', TAtlasItemKind.Constructor_);
  mEntry.Directives := ['overload', 'deprecated'];
  mTags := TAtlasItemPresentation.Tags(mEntry);
  Assert.AreEqual(2, Integer(Length(mTags)));
  Assert.AreEqual('constructor', mTags[0].Text);
  Assert.AreEqual('deprecated', mTags[1].Text);
  Assert.AreEqual<TAtlasTagKind>(TAtlasTagKind.Warn, mTags[1].Kind);
end;

procedure TAtlasPresentationTests.ScopeTagsNameOrigin;

  function TagOf(const AName: string; AKind: TAtlasItemKind; AScope: Integer; const AClass: string;
    const AUnit: string): string; overload;
  var
    mEntry: TAtlasCompletionItem;
    mTags: TAtlasTags;
  begin
    mEntry := Item(AName, AKind);
    mEntry.Scope := AScope;
    mEntry.DeclaringClass := AClass;
    mEntry.DeclaringUnit := AUnit;
    mTags := TAtlasItemPresentation.Tags(mEntry);
    if Length(mTags) = 0 then
    begin
      Exit('');
    end;
    Result := mTags[0].Text;
  end;

function TagOf(const AName: string; AKind: TAtlasItemKind; AScope: Integer): string; overload;
begin
  Result := TagOf(AName, AKind, AScope, '', '');
end;

function TagOf(const AName: string; AKind: TAtlasItemKind; AScope: Integer; const AClass: string): string; overload;
begin
  Result := TagOf(AName, AKind, AScope, AClass, '');
end;

begin
  // #488: woher ein Name ohne Punkt davor stammt.
  Assert.AreEqual('lokal', TagOf('Total', TAtlasItemKind.Variable, 1));
  Assert.AreEqual('Parameter', TagOf('ACustomer', TAtlasItemKind.Variable, 2));
  Assert.AreEqual('Feld', TagOf('FDiscount', TAtlasItemKind.Field, 3, 'TKasse'));
  Assert.AreEqual('Eigenschaft', TagOf('Discount', TAtlasItemKind.Property_, 3, 'TKasse'));
  Assert.AreEqual('TKasse', TagOf('Calc', TAtlasItemKind.Method, 3, 'TKasse'));
  Assert.AreEqual('Unit', TagOf('TKasse', TAtlasItemKind.Class_, 4));
  Assert.AreEqual('System.SysUtils', TagOf('Format', TAtlasItemKind.Method, 5, '', 'System.SysUtils'));
  // Nach einem Punkt keine Herkunft.
  Assert.AreEqual('', TagOf('Count', TAtlasItemKind.Property_, 0, 'TStrings'));
end;

procedure TAtlasPresentationTests.HighlightsPrefixWordStartsSubstringSubsequence;
begin
  Assert.AreEqual('1,2,3', Positions(TAtlasItemPresentation.Highlights('tst', 'TStringList')));
  Assert.AreEqual('1,2,8', Positions(TAtlasItemPresentation.Highlights('TSL', 'TStringList')));
  Assert.AreEqual('4,5,6', Positions(TAtlasItemPresentation.Highlights('rin', 'TStringList')));
  Assert.AreEqual('2,3,8', Positions(TAtlasItemPresentation.Highlights('stl', 'TStringList')));
  Assert.AreEqual('1,2,3,4,5,6', Positions(TAtlasItemPresentation.Highlights('length', 'Length')));
end;

procedure TAtlasPresentationTests.NoHighlightsWithoutMatch;
begin
  Assert.AreEqual('', Positions(TAtlasItemPresentation.Highlights('xyz', 'TStringList')));
  Assert.AreEqual('', Positions(TAtlasItemPresentation.Highlights('', 'TStringList')));
  // Verstreute Treffer zählen nicht (wie beim Filtern).
  Assert.AreEqual('', Positions(TAtlasItemPresentation.Highlights('myLis', 'ERROR_TOO_MANY_LINKS')));
end;

procedure TAtlasPaletteTests.InlayHintColorsMixFromBackground;
var
  mBack: TAtlasColor;
  mColors: TAtlasColors;
  mHint: TAtlasHintColors;
begin
  // Hell: Rollen der hellen Palette, gemischt mit den bisherigen Anteilen 0,8 / 0,45 / 0,2.
  mBack := TAtlasColorMath.FromHex('#FFFFFF');
  mColors := TAtlasColors.Light;
  mHint := TAtlasColors.InlayHint(mBack);
  Assert.AreEqual(TAtlasColorMath.Mix(mColors.Text, mBack, 0.8), mHint.Text);
  Assert.AreEqual(TAtlasColorMath.Mix(mColors.Accent, mBack, 0.45), mHint.Pen);
  Assert.AreEqual(TAtlasColorMath.Mix(mColors.Accent, mBack, 0.2), mHint.Fill);
  // Dunkel: Rollen der dunklen Palette.
  mBack := TAtlasColorMath.FromHex('#1E1E1E');
  mColors := TAtlasColors.Dark;
  mHint := TAtlasColors.InlayHint(mBack);
  Assert.AreEqual(TAtlasColorMath.Mix(mColors.Text, mBack, 0.8), mHint.Text);
  Assert.AreEqual(TAtlasColorMath.Mix(mColors.Accent, mBack, 0.2), mHint.Fill);
end;

procedure TAtlasPaletteTests.ChromeColorsFollowTheIdeToolbar;
var
  mFace, mText: TAtlasColor;
  mColors: TAtlasColors;
begin
  // Dunkles IDE-Thema: Fläche der Werkzeugleiste statt des fast schwarzen Gutter der Palette.
  mFace := TAtlasColorMath.FromHex('#2D2D30');
  mText := TAtlasColorMath.FromHex('#F1F1F1');
  mColors := TAtlasColors.ForChrome(mFace, mText);
  Assert.IsTrue(mColors.IsDark);
  Assert.AreEqual(mFace, mColors.Gutter);
  Assert.AreEqual(mFace, mColors.Surface);
  Assert.AreEqual(mText, mColors.Text);
  Assert.AreEqual(TAtlasColorMath.Mix(mText, mFace, 0.7), mColors.Muted);
  Assert.AreEqual(TAtlasColorMath.Mix(mText, mFace, 0.18), mColors.Line);
  Assert.AreEqual(TAtlasColors.Dark.Badges[TAtlasBadgeKind.Type_].Background,
    mColors.Badges[TAtlasBadgeKind.Type_].Background, 'Badges aus der dunklen Palette');
  Assert.IsTrue(TAtlasColorMath.Contrast(mColors.Muted, mFace) >= 4.5, 'gedämpfter Text lesbar');
  // Helles Thema.
  mFace := TAtlasColorMath.FromHex('#F0F0F0');
  mText := TAtlasColorMath.FromHex('#000000');
  mColors := TAtlasColors.ForChrome(mFace, mText);
  Assert.IsFalse(mColors.IsDark);
  Assert.AreEqual(mFace, mColors.Gutter);
  Assert.IsTrue(TAtlasColorMath.Contrast(mColors.Muted, mFace) >= 4.5, 'gedämpfter Text lesbar (hell)');
  Assert.AreNotEqual(mFace, mColors.Selection, 'Auswahl abgesetzt');
  // Fenster mit Inhalt: Fläche aus dem Thema, Gutter leicht abgesetzt.
  mFace := TAtlasColorMath.FromHex('#36414A');
  mText := TAtlasColorMath.FromHex('#E3E7ED');
  mColors := TAtlasColors.ForWindow(mFace, mText);
  Assert.IsTrue(mColors.IsDark);
  Assert.AreEqual(mFace, mColors.Surface, 'Fläche des Themas statt der festen Palette');
  Assert.AreEqual(mText, mColors.Text);
  Assert.AreEqual(TAtlasColorMath.Mix(mText, mFace, cAtlasMixWindowGutter), mColors.Gutter);
  Assert.AreNotEqual(mFace, mColors.Gutter, 'Gutter abgesetzt');
  Assert.IsTrue(TAtlasColorMath.Contrast(mColors.Muted, mFace) >= 4.5, 'gedämpfter Text lesbar (Fenster)');
end;

{ TAtlasWrapTests }

function TAtlasWrapTests.Cum(const AText: string): TArray<Integer>;
var
  mIndex: Integer;
begin
  // Jedes Zeichen 10 Pixel breit.
  Result := nil;
  SetLength(Result, Length(AText) + 1);
  for mIndex := 0 to Length(AText) do
  begin
    Result[mIndex] := 10 * mIndex;
  end;
end;

procedure TAtlasWrapTests.WrapFitsOneLine;
var
  mLines: TArray<TPoint>;
begin
  mLines := TAtlasWrap.AtSpaces('a bc d', Cum('a bc d'), 100, 0);
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.AreEqual(0, mLines[0].X);
  Assert.AreEqual(6, mLines[0].Y);
end;

procedure TAtlasWrapTests.WrapBreaksAtSpace;
var
  mLines: TArray<TPoint>;
begin
  // „procedure Foo(A: Integer)“: 25 Zeichen, Breite 150 = 15 Zeichen.
  mLines := TAtlasWrap.AtSpaces('procedure Foo(A: Integer)', Cum('procedure Foo(A: Integer)'), 150, 0);
  Assert.AreEqual(2, Integer(Length(mLines)));
  Assert.AreEqual(0, mLines[0].X);
  Assert.AreEqual(10, mLines[0].Y);
  Assert.AreEqual(10, mLines[1].X);
  Assert.AreEqual(25, mLines[1].Y);
end;

procedure TAtlasWrapTests.WrapIndentNarrowsFollowLines;
var
  mLines: TArray<TPoint>;
begin
  // Erste Zeile 8 Zeichen, Folgezeilen um 3 Zeichen schmaler (5).
  mLines := TAtlasWrap.AtSpaces('aa bb cc dd ee', Cum('aa bb cc dd ee'), 80, 30);
  Assert.AreEqual(3, Integer(Length(mLines)));
  Assert.AreEqual(0, mLines[0].X);
  Assert.AreEqual(6, mLines[0].Y);
  Assert.AreEqual(6, mLines[1].X);
  Assert.AreEqual(9, mLines[1].Y);
  Assert.AreEqual(9, mLines[2].X);
  Assert.AreEqual(14, mLines[2].Y);
end;

procedure TAtlasWrapTests.WrapLongWordStandsAlone;
var
  mLines: TArray<TPoint>;
begin
  mLines := TAtlasWrap.AtSpaces('a Sehrlangeswort b', Cum('a Sehrlangeswort b'), 50, 0);
  Assert.AreEqual(3, Integer(Length(mLines)));
  Assert.AreEqual(0, mLines[0].X);
  Assert.AreEqual(2, mLines[0].Y);
  Assert.AreEqual(2, mLines[1].X);
  Assert.AreEqual(17, mLines[1].Y);
  Assert.AreEqual(17, mLines[2].X);
  Assert.AreEqual(18, mLines[2].Y);
end;

procedure TAtlasWrapTests.WrapEmptyText;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasWrap.AtSpaces('', Cum(''), 100, 0))));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasColorTests);
  TDUnitX.RegisterTestFixture(TAtlasWrapTests);
  TDUnitX.RegisterTestFixture(TAtlasPaletteTests);
  TDUnitX.RegisterTestFixture(TAtlasScalingTests);
  TDUnitX.RegisterTestFixture(TAtlasSyntaxTests);
  TDUnitX.RegisterTestFixture(TAtlasPresentationTests);

end.
