unit Atlas.Vcl.Commands.Palette.Tests;

// Fenster der Befehlspalette: Basis TAtlasPopupForm (Dialogschrift eine Stufe
// größer, Farben folgen dem Themenwechsel), Einträge, die nur den Suchtext
// ergänzen (#2438), und die Auswahl, wenn eine Gruppe neu ankommt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Commands.Contract,
  Atlas.Vcl.Commands.Palette;

type
  [TestFixture]
  TAtlasPaletteWindowTests = class
  private
    /// <summary>Gemeldete Eingaben, je mit Semikolon.</summary>
    FPatterns: string;
    /// <summary>Ausgeführte Einträge und „zu“, je mit Semikolon.</summary>
    FRuns: string;
    /// <summary>Fenster, das Eingaben, Ausführen und Schließen meldet.</summary>
    function NewWindow: TAtlasPaletteWindow;
    /// <summary>Taste AKey in AWindow.</summary>
    procedure Press(AWindow: TAtlasPaletteWindow; AKey: Word);
    /// <summary>Vorschlag, der ARewrite in die Palette setzt.</summary>
    function Suggestion(const ARewrite: string): TAtlasCommand;
    /// <summary>Gruppe mit AItems.</summary>
    function Group(const AItems: TArray<TAtlasCommand>): TAtlasPaletteGroup;
  public
    /// <summary>Gemerkte Texte leeren.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Schrift aus dem Themendienst, eine Stufe größer; ein Themenwechsel holt die neuen Farben.</summary>
    [Test]
    procedure FollowsIdeTheme;
    /// <summary>Enter auf einem Eintrag mit Rewrite: neuer Suchtext, neue Suche, die Palette bleibt offen.</summary>
    [Test]
    procedure RewriteSetsTheSearchText;
    /// <summary>Kommt die Gruppe neu, bleibt ein mit den Pfeilen gewählter Eintrag gewählt.</summary>
    [Test]
    procedure MovedSelectionStaysOnItsItem;
    /// <summary>Unbewegt ist nach jeder Ankunft der erste Eintrag gewählt.</summary>
    [Test]
    procedure UnmovedSelectionIsTheFirstItem;
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Graphics,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Theme.Service;

type
  /// <summary>Zugriff auf die geschützten Methoden des Fensters.</summary>
  TPaletteAccess = class(TAtlasPaletteWindow);

{ TAtlasPaletteWindowTests }

procedure TAtlasPaletteWindowTests.TearDown;
begin
  FPatterns := '';
  FRuns := '';
end;

function TAtlasPaletteWindowTests.NewWindow: TAtlasPaletteWindow;
begin
  Result := TAtlasPaletteWindow.CreatePalette(nil, nil, nil, TAtlasColors.Light);
  Result.OnPattern :=
    procedure(APattern: string)
    begin
      FPatterns := FPatterns + APattern + ';';
    end;
  Result.OnGroupExecute :=
    procedure(AItem: TAtlasCommand; AAction: TAtlasPaletteAction)
    begin
      FRuns := FRuns + AItem.Id + ';';
    end;
  Result.OnClosed :=
    procedure
    begin
      FRuns := FRuns + 'zu;';
    end;
end;

procedure TAtlasPaletteWindowTests.Press(AWindow: TAtlasPaletteWindow; AKey: Word);
var
  mKey: Word;
begin
  mKey := AKey;
  TPaletteAccess(AWindow).KeyDown(mKey, []);
end;

function TAtlasPaletteWindowTests.Suggestion(const ARewrite: string): TAtlasCommand;
begin
  Result := Default(TAtlasCommand);
  Result.Caption := ARewrite;
  Result.Rewrite := ARewrite;
end;

function TAtlasPaletteWindowTests.Group(const AItems: TArray<TAtlasCommand>): TAtlasPaletteGroup;
begin
  Result := TAtlasPaletteGroup.Create('Issues', 'Suche im Tracker …', '', AItems);
end;

procedure TAtlasPaletteWindowTests.RewriteSetsTheSearchText;
var
  mWindow: TAtlasPaletteWindow;
begin
  mWindow := NewWindow;
  try
    mWindow.SetGroup(Group([Suggestion('#Status: Offen')]));
    Press(mWindow, VK_RETURN);
    Assert.AreEqual('#Status: Offen', mWindow.Pattern);
    Assert.AreEqual('#Status: Offen;', FPatterns, 'sucht neu');
    Assert.AreEqual('', FRuns, 'offen, nichts ausgeführt');
    Press(mWindow, VK_BACK);
    Assert.AreEqual('#Status: Offe', mWindow.Pattern, 'es geht weiter');
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasPaletteWindowTests.MovedSelectionStaysOnItsItem;
var
  mWindow: TAtlasPaletteWindow;
  mFirst, mSecond: TAtlasCommand;
begin
  mWindow := NewWindow;
  try
    mFirst := Suggestion('#Status: Offen');
    mSecond := Suggestion('#Status: Offline');
    mWindow.SetGroup(Group([mFirst, mSecond]));
    Press(mWindow, VK_DOWN);
    mWindow.SetGroup(Group([Suggestion('#Status: Of'), mFirst, mSecond]));
    Press(mWindow, VK_RETURN);
    Assert.AreEqual('#Status: Offline', mWindow.Pattern);
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasPaletteWindowTests.UnmovedSelectionIsTheFirstItem;
var
  mWindow: TAtlasPaletteWindow;
  mOld: TAtlasCommand;
begin
  mWindow := NewWindow;
  try
    mOld := Suggestion('#Status: Offline');
    mWindow.SetGroup(Group([mOld]));
    mWindow.SetGroup(Group([Suggestion('#Status: Offen'), mOld]));
    Press(mWindow, VK_RETURN);
    Assert.AreEqual('#Status: Offen', mWindow.Pattern);
  finally
    mWindow.Free;
  end;
end;

procedure TAtlasPaletteWindowTests.FollowsIdeTheme;
var
  mWindow: TAtlasPaletteWindow;
  mDark: TAtlasColors;
begin
  mDark := TAtlasColors.Dark;
  mWindow := TAtlasPaletteWindow.CreatePalette(nil, nil, nil, TAtlasColors.Light);
  try
    Assert.AreEqual(TAtlasUiTheme.cFontName, string(mWindow.Font.Name));
    Assert.AreEqual(TAtlasUiTheme.cFontSize + 1, mWindow.Font.Size, 'eine Stufe größer als die Dialogschrift');
    Assert.IsTrue(TAtlasUiTheme.Subscribed(mWindow), 'meldet sich beim Themendienst an');
    TAtlasUiTheme.Install(
      function: TAtlasColors
      begin
        Result := TAtlasColors.Dark;
      end, nil, nil);
    try
      TAtlasUiTheme.Changed;
    finally
      TAtlasUiTheme.Uninstall;
    end;
    Assert.AreEqual(Integer(TColor(mDark.Surface)), Integer(mWindow.Color), 'Fläche im neuen Thema');
    Assert.AreEqual(Int64(mDark.Accent), Int64(mWindow.Colors.Accent), 'Farben zum Zeichnen im neuen Thema');
  finally
    mWindow.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPaletteWindowTests);

end.
