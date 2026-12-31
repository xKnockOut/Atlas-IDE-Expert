unit Atlas.IDE.Base.Commands.Adapters.PaletteSources.Tests;

// Tests der Verteilung der Zusatzquellen der Befehlspalette (#2294): Präfix wählt die Quelle, sonst die ohne
// Präfix; Gruppe und Ausführen der aktiven Quelle; Combine reicht eine einzelne Quelle ohne Präfix durch.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasModulePaletteSourcesTests = class
  private
    FShown: string;
    FLog: string;
    function Log: TProc<string>;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PrefixChoosesSource;
    [Test]
    procedure PrefixIgnoresCase;
    [Test]
    procedure ExecuteGoesToActiveSource;
    [Test]
    procedure CombineKeepsSingleSource;
    /// <summary>Nur Quellen mit Präfix und eine Eingabe ohne Präfix: Die Palette zeigt keine Gruppe, keine Quelle
    /// wird gefragt oder ausgeführt.</summary>
    [Test]
    procedure WithoutMatchingPrefixNoSourceAnswers;
  end;

implementation

uses
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Base.Commands.Adapters.PaletteSources;

type
  /// <summary>Quelle zum Schein: zeigt ihren Namen samt Eingabe als Gruppe und meldet Aufrufe an ALog.</summary>
  TFakeSource = class(TInterfacedObject, IAtlasPaletteSource)
  private
    FName: string;
    FLog: TProc<string>;
    FShow: TProc<TAtlasPaletteGroup>;
  public
    constructor Create(const AName: string; const ALog: TProc<string>);
    procedure Opened(const AShow: TProc<TAtlasPaletteGroup>);
    procedure Changed(const APattern: string);
    procedure Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
    procedure Closed;
  end;

  TFakePrefixSource = class(TFakeSource, IAtlasPalettePrefix)
  public
    function Prefix: string;
  end;

  /// <summary>Präfix aus Buchstaben („option:“, #792): Groß- und Kleinschreibung der Eingabe zählt nicht.</summary>
  TFakeWordSource = class(TFakeSource, IAtlasPalettePrefix)
  public
    function Prefix: string;
  end;

constructor TFakeSource.Create(const AName: string; const ALog: TProc<string>);
begin
  inherited Create;
  FName := AName;
  FLog := ALog;
end;

procedure TFakeSource.Opened(const AShow: TProc<TAtlasPaletteGroup>);
begin
  FShow := AShow;
end;

procedure TFakeSource.Changed(const APattern: string);
begin
  FLog(FName + ':' + APattern + ';');
  FShow(TAtlasPaletteGroup.Create(FName, '', APattern, nil));
end;

procedure TFakeSource.Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
begin
  FLog(FName + '!' + AItem.Id + ';');
end;

procedure TFakeSource.Closed;
begin
  FShow := nil;
end;

function TFakePrefixSource.Prefix: string;
begin
  Result := '?';
end;

function TFakeWordSource.Prefix: string;
begin
  Result := 'option:';
end;

{ TAtlasModulePaletteSourcesTests }

function TAtlasModulePaletteSourcesTests.Log: TProc<string>;
var
  mSelf: TAtlasModulePaletteSourcesTests;
begin
  mSelf := Self;
  Result :=
    procedure(AText: string)
    begin
      mSelf.FLog := mSelf.FLog + AText;
    end;
end;

procedure TAtlasModulePaletteSourcesTests.Setup;
begin
  FShown := '';
  FLog := '';
end;

procedure TAtlasModulePaletteSourcesTests.TearDown;
begin
  FShown := '';
  FLog := '';
end;

procedure TAtlasModulePaletteSourcesTests.PrefixChoosesSource;
var
  mSources, mMeaning, mIssues: IAtlasPaletteSource;
  mSelf: TAtlasModulePaletteSourcesTests;
begin
  mSelf := Self;
  mMeaning := TFakePrefixSource.Create('meaning', Log());
  mIssues := TFakeSource.Create('issues', Log());
  mSources := TAtlasModulePaletteSources.Combine(TArray<IAtlasPaletteSource>.Create(mMeaning, nil, mIssues));
  mSources.Opened(
    procedure(AGroup: TAtlasPaletteGroup)
    begin
      mSelf.FShown := AGroup.Title;
    end);
  mSources.Changed('build');
  Assert.AreEqual('issues', FShown);
  mSources.Changed('?rabatt');
  Assert.AreEqual('meaning', FShown);
  Assert.AreEqual('issues:build;meaning:?rabatt;', FLog, 'nur die aktive Quelle fragt');
  mSources.Closed;
end;

procedure TAtlasModulePaletteSourcesTests.PrefixIgnoresCase;
var
  mSources: IAtlasPaletteSource;
  mSelf: TAtlasModulePaletteSourcesTests;
begin
  mSelf := Self;
  mSources := TAtlasModulePaletteSources.Combine(TArray<IAtlasPaletteSource>.Create(
    TFakeWordSource.Create('options', Log()), TFakeSource.Create('issues', Log())));
  mSources.Opened(
    procedure(AGroup: TAtlasPaletteGroup)
    begin
      mSelf.FShown := AGroup.Title;
    end);
  mSources.Changed('Option: range');
  Assert.AreEqual('options', FShown, 'Großschreibung am Anfang');
  mSources.Changed('OPTION:$R');
  Assert.AreEqual('options', FShown, 'Großbuchstaben');
  mSources.Changed('optional');
  Assert.AreEqual('issues', FShown, 'ohne Doppelpunkt kein Präfix');
  mSources.Closed;
end;

procedure TAtlasModulePaletteSourcesTests.ExecuteGoesToActiveSource;
var
  mSources, mMeaning, mIssues: IAtlasPaletteSource;
  mItem: TAtlasCommand;
begin
  mIssues := TFakeSource.Create('issues', Log());
  mMeaning := TFakePrefixSource.Create('meaning', Log());
  mSources := TAtlasModulePaletteSources.Combine(TArray<IAtlasPaletteSource>.Create(mIssues, mMeaning));
  mSources.Opened(
    procedure(AGroup: TAtlasPaletteGroup)
    begin
    end);
  mItem := Default(TAtlasCommand);
  mItem.Id := 'x';
  mSources.Changed('?frage');
  mSources.Execute(mItem, TAtlasPaletteAction.Open);
  Assert.AreEqual('meaning:?frage;meaning!x;', FLog);
  // Die Quelle ohne Präfix steht vorn: Sie bekommt die Eingabe ohne Präfix.
  mSources.Changed('build');
  mSources.Execute(mItem, TAtlasPaletteAction.Open);
  Assert.AreEqual('meaning:?frage;meaning!x;issues:build;issues!x;', FLog);
  mSources.Closed;
end;

procedure TAtlasModulePaletteSourcesTests.CombineKeepsSingleSource;
var
  mSingle, mCombined: IAtlasPaletteSource;
begin
  mSingle := TFakeSource.Create('issues', Log());
  mCombined := TAtlasModulePaletteSources.Combine(TArray<IAtlasPaletteSource>.Create(nil, mSingle));
  Assert.AreSame(mSingle, mCombined, 'eine Quelle ohne Präfix bleibt sie selbst');
  mCombined := TAtlasModulePaletteSources.Combine(nil);
  Assert.IsNull(mCombined);
  mSingle := TFakePrefixSource.Create('meaning', Log());
  mCombined := TAtlasModulePaletteSources.Combine(TArray<IAtlasPaletteSource>.Create(mSingle));
  Assert.AreNotSame(mSingle, mCombined, 'mit Präfix verteilt');
end;

procedure TAtlasModulePaletteSourcesTests.WithoutMatchingPrefixNoSourceAnswers;
var
  mSources: IAtlasPaletteSource;
  mSelf: TAtlasModulePaletteSourcesTests;
  mItem: TAtlasCommand;
begin
  mSelf := Self;
  mSources := TAtlasModulePaletteSources.Combine(TArray<IAtlasPaletteSource>.Create(
    TFakePrefixSource.Create('meaning', Log()), TFakeWordSource.Create('options', Log())));
  mSources.Opened(
    procedure(AGroup: TAtlasPaletteGroup)
    begin
      mSelf.FShown := 'Gruppe ' + AGroup.Title;
    end);
  mSources.Changed('?rabatt');
  Assert.AreEqual('Gruppe meaning', FShown);
  mSources.Changed('build');
  Assert.AreEqual('Gruppe ', FShown, 'leere Gruppe statt der letzten');
  mItem := Default(TAtlasCommand);
  mItem.Id := 'x';
  mSources.Execute(mItem, TAtlasPaletteAction.Open);
  Assert.AreEqual('meaning:?rabatt;', FLog, 'ohne Präfix fragt und führt keine Quelle aus');
  mSources.Closed;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasModulePaletteSourcesTests);

end.
