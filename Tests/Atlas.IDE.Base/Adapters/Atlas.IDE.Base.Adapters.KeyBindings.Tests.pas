unit Atlas.IDE.Base.Adapters.KeyBindings.Tests;

// Tasten von Atlas: belegen, erfragen und beim Freigeben der letzten Referenz abmelden.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasKeyBindingsTests = class
  public
    /// <summary>Die Taste bleibt, solange jemand die Belegung hält, und wird genau einmal abgemeldet.</summary>
    [Test]
    procedure ReleasesWithLastReference;
    [Test]
    procedure CommandShortCutsComeFromHook;
    /// <summary>Die Taste wird mit Name, Anzeige und Aktion angelegt; ihre Aktion läuft über sie.</summary>
    [Test]
    procedure NewBindingKeepsItsAction;
    /// <summary>Besitzer und Entscheidung gelten der gefragten Taste, mit Vorrang und Anlass.</summary>
    [Test]
    procedure ConflictQuestionsReachTheHooks;
    /// <summary>Fremde Vervollständigungen werden bei jeder Frage neu erhoben.</summary>
    [Test]
    procedure ForeignCompletionsAreAskedEachTime;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.KeyBindings,
  Atlas.IDE.Base.Adapters.KeyBindings;

/// <summary>Belegung, die Aufrufe in ALog festhält.</summary>
function LoggedHooks(const ALog: TProc<string>): TAtlasKeyBindingsHooks;
begin
  Result := Default(TAtlasKeyBindingsHooks);
  Result.NewBinding :=
    function(const AName, ADisplayName: string; const AAction: TProc): TAtlasKeyBindingParts
    begin
      Result.Rebind :=
        procedure(AKey: Word; APriority: Boolean; const AWhat: string)
        begin
          ALog(Format('%d %d %s;', [AKey, Ord(APriority), AWhat]));
        end;
      Result.Key :=
        function: Word
        begin
          Result := 7;
        end;
      Result.Release :=
        procedure
        begin
          ALog('frei;');
        end;
    end;
end;

{ TAtlasKeyBindingsTests }

procedure TAtlasKeyBindingsTests.ReleasesWithLastReference;
var
  mBindings: IAtlasKeyBindings;
  mFirst: IAtlasKeyBinding;
  mSecond: IAtlasKeyBinding;
  mLog: string;
begin
  mBindings := TAtlasKeyBindings.Create(LoggedHooks(
    procedure(AText: string)
    begin
      mLog := mLog + AText;
    end));
  mFirst := mBindings.NewBinding('Name', 'Anzeige', nil);
  mFirst.Rebind(5, True, 'Suche');
  Assert.AreEqual(7, Integer(mFirst.Key));
  mSecond := mFirst;
  mFirst := nil;
  Assert.AreEqual('5 1 Suche;', mLog, 'eine Referenz hält die Taste noch');
  mSecond := nil;
  Assert.AreEqual('5 1 Suche;frei;', mLog);
end;

procedure TAtlasKeyBindingsTests.CommandShortCutsComeFromHook;
var
  mHooks: TAtlasKeyBindingsHooks;
  mBindings: IAtlasKeyBindings;
  mShortCuts: TFunc<string, string>;
begin
  mHooks := Default(TAtlasKeyBindingsHooks);
  mHooks.CommandShortCuts :=
    function: TFunc<string, string>
    begin
      Result :=
        function(AId: string): string
        begin
          Result := 'Strg+' + AId;
        end;
    end;
  mBindings := TAtlasKeyBindings.Create(mHooks);
  mShortCuts := mBindings.CommandShortCuts();
  Assert.AreEqual('Strg+F', mShortCuts('F'));
end;

procedure TAtlasKeyBindingsTests.NewBindingKeepsItsAction;
var
  mHooks: TAtlasKeyBindingsHooks;
  mBindings: IAtlasKeyBindings;
  mBinding: IAtlasKeyBinding;
  mNames: string;
  mAction: TProc;
  mRuns: Integer;
begin
  mHooks := Default(TAtlasKeyBindingsHooks);
  mHooks.NewBinding :=
    function(const AName, ADisplayName: string; const AAction: TProc): TAtlasKeyBindingParts
    begin
      mNames := AName + '|' + ADisplayName;
      mAction := AAction;
      Result := Default(TAtlasKeyBindingParts);
    end;
  mRuns := 0;
  mBindings := TAtlasKeyBindings.Create(mHooks);
  mBinding := mBindings.NewBinding('atlas.search', 'Suchen',
    procedure
    begin
      Inc(mRuns);
    end);
  Assert.AreEqual('atlas.search|Suchen', mNames);
  mAction();
  Assert.AreEqual(1, mRuns);
  mAction := nil;
  mBinding := nil;
end;

procedure TAtlasKeyBindingsTests.ConflictQuestionsReachTheHooks;
const
  cOwned = 75;
  cFree = 76;
var
  mHooks: TAtlasKeyBindingsHooks;
  mBindings: IAtlasKeyBindings;
  mWhat: string;
begin
  mHooks := Default(TAtlasKeyBindingsHooks);
  mHooks.Owner :=
    function(AShortCut: Word): string
    begin
      Result := '';
      if AShortCut = cOwned then
      begin
        Result := 'Andere Erweiterung';
      end;
    end;
  mHooks.Decide :=
    function(AShortCut: Word; APriority: Boolean; const AWhat: string): Boolean
    begin
      mWhat := AWhat;
      Result := APriority or (AShortCut <> cOwned);
    end;
  mBindings := TAtlasKeyBindings.Create(mHooks);
  Assert.AreEqual('Andere Erweiterung', mBindings.Owner(cOwned));
  Assert.AreEqual('', mBindings.Owner(cFree));
  Assert.IsFalse(mBindings.Decide(cOwned, False, 'Suche'), 'fremde Taste ohne Vorrang');
  Assert.AreEqual('Suche', mWhat);
  Assert.IsTrue(mBindings.Decide(cOwned, True, 'Suche'), 'mit Vorrang');
  Assert.IsTrue(mBindings.Decide(cFree, False, 'Suche'), 'freie Taste');
end;

procedure TAtlasKeyBindingsTests.ForeignCompletionsAreAskedEachTime;
var
  mHooks: TAtlasKeyBindingsHooks;
  mBindings: IAtlasKeyBindings;
  mLoaded: string;
begin
  mHooks := Default(TAtlasKeyBindingsHooks);
  mHooks.ForeignCompletions :=
    function: TArray<string>
    begin
      Result := TArray<string>.Create('Erste');
      if mLoaded <> '' then
      begin
        Result := Result + TArray<string>.Create(mLoaded);
      end;
    end;
  mBindings := TAtlasKeyBindings.Create(mHooks);
  Assert.AreEqual('Erste', string.Join(',', mBindings.ForeignCompletions));
  mLoaded := 'Zweite';
  Assert.AreEqual('Erste,Zweite', string.Join(',', mBindings.ForeignCompletions), 'später geladen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasKeyBindingsTests);

end.
