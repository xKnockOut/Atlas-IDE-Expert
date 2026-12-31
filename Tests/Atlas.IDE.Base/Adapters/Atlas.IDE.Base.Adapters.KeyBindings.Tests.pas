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

initialization
  TDUnitX.RegisterTestFixture(TAtlasKeyBindingsTests);

end.
