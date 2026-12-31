unit Atlas.IDE.Base.Adapters.CommandRegistry.Tests;

// Anmeldung in der Befehlspalette: ohne Bedingung ist der Befehl immer sichtbar.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasPaletteCommandRegistryTests = class
  public
    /// <summary>Die kurze Fassung meldet ohne Bedingung an.</summary>
    [Test]
    procedure ShortFormIsAlwaysVisible;
    /// <summary>Angaben, Ablauf und Bedingung kommen unverändert an.</summary>
    [Test]
    procedure PassesConditionAndAction;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Base.Adapters.CommandRegistry;

{ TAtlasPaletteCommandRegistryTests }

procedure TAtlasPaletteCommandRegistryTests.ShortFormIsAlwaysVisible;
var
  mRegistry: IAtlasCommandRegistry;
  mConditional: Boolean;
begin
  mConditional := True;
  mRegistry := TAtlasPaletteCommandRegistry.Create(
    procedure(const AId, ACaption, ADescription: string; const AProc: TProc; const AVisible: TFunc<Boolean>)
    begin
      mConditional := Assigned(AVisible);
    end);
  mRegistry.RegisterCommand('a', 'b', 'c',
    procedure
    begin
    end);
  Assert.IsFalse(mConditional);
end;

procedure TAtlasPaletteCommandRegistryTests.PassesConditionAndAction;
var
  mRegistry: IAtlasCommandRegistry;
  mText: string;
  mRuns: Integer;
begin
  mRuns := 0;
  mRegistry := TAtlasPaletteCommandRegistry.Create(
    procedure(const AId, ACaption, ADescription: string; const AProc: TProc; const AVisible: TFunc<Boolean>)
    begin
      mText := AId + '|' + ACaption + '|' + ADescription;
      if not AVisible() then
      begin
        AProc();
      end;
    end);
  mRegistry.RegisterCommand('find', 'Suchen', 'Im Projekt',
    procedure
    begin
      Inc(mRuns);
    end,
    function: Boolean
    begin
      Result := False;
    end);
  Assert.AreEqual('find|Suchen|Im Projekt', mText);
  Assert.AreEqual(1, mRuns);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPaletteCommandRegistryTests);

end.
