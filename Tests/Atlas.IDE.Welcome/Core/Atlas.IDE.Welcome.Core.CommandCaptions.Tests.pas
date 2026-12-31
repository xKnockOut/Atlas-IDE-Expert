/// <summary>Tests der Beschriftungen der Befehlspalette: Vorsatz, unbekannte Befehle, Alter der Liste.</summary>
unit Atlas.IDE.Welcome.Core.CommandCaptions.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasCommandCaptionsTests = class
  public
    /// <summary>Tastenmarken und der Vorsatz „Atlas: “ gehören nicht auf den Knopf.</summary>
    [Test]
    procedure CaptionIsCleaned;
    /// <summary>Ein Befehl, den die Palette nicht kennt, hat keine Beschriftung; der Knopf ist dann gesperrt.</summary>
    [Test]
    procedure UnknownCommandHasNoCaption;
    /// <summary>Die Liste der Palette ist teuer: höchstens alle fünf Sekunden neu.</summary>
    [Test]
    procedure PaletteIsReadOnlyWhenOld;
  end;

implementation

uses
  System.DateUtils,
  System.SysUtils,
  Atlas.IDE.Welcome.Core.CommandCaptions,
  Atlas.Plugin.Commands.Contract;

/// <summary>Befehl AId mit der Beschriftung ACaption.</summary>
function NewCommand(const AId, ACaption: string): TAtlasCommand;
begin
  Result := Default(TAtlasCommand);
  Result.Id := AId;
  Result.Caption := ACaption;
end;

{ TAtlasCommandCaptionsTests }

procedure TAtlasCommandCaptionsTests.CaptionIsCleaned;
var
  mCommands: TAtlasOwnTileCommandCaptions;
begin
  mCommands := TAtlasOwnTileCommandCaptions.Create(
    function: TArray<TAtlasCommand>
    begin
      Result := TArray<TAtlasCommand>.Create(NewCommand('Atlas.Tests', 'Atlas: &Tests ausführen'),
        NewCommand('ProjectBuildCommand', '&Build Projekt'));
    end,
    function: TDateTime
    begin
      Result := EncodeDate(2026, 10, 1);
    end);
  try
    Assert.AreEqual('Tests ausführen', mCommands.CaptionOf('atlas.tests'));
    Assert.AreEqual('Build Projekt', mCommands.CaptionOf('ProjectBuildCommand'));
  finally
    mCommands.Free;
  end;
end;

procedure TAtlasCommandCaptionsTests.UnknownCommandHasNoCaption;
var
  mCommands: TAtlasOwnTileCommandCaptions;
begin
  mCommands := TAtlasOwnTileCommandCaptions.Create(
    function: TArray<TAtlasCommand>
    begin
      Result := TArray<TAtlasCommand>.Create(NewCommand('', 'Ohne Kennung'));
    end,
    function: TDateTime
    begin
      Result := EncodeDate(2026, 10, 1);
    end);
  try
    Assert.AreEqual('', mCommands.CaptionOf('Weg'));
    Assert.AreEqual('', mCommands.CaptionOf(''), 'leere Kennung');
  finally
    mCommands.Free;
  end;
end;

procedure TAtlasCommandCaptionsTests.PaletteIsReadOnlyWhenOld;
var
  mCommands: TAtlasOwnTileCommandCaptions;
  mNow: TDateTime;
  mReads: Integer;
begin
  mNow := EncodeDate(2026, 10, 1);
  mReads := 0;
  mCommands := TAtlasOwnTileCommandCaptions.Create(
    function: TArray<TAtlasCommand>
    begin
      Inc(mReads);
      Result := TArray<TAtlasCommand>.Create(NewCommand('A', 'Stand ' + mReads.ToString));
    end,
    function: TDateTime
    begin
      Result := mNow;
    end);
  try
    Assert.AreEqual('Stand 1', mCommands.CaptionOf('A'));
    mNow := IncSecond(mNow, 4);
    Assert.AreEqual('Stand 1', mCommands.CaptionOf('A'), 'noch frisch');
    Assert.AreEqual('', mCommands.CaptionOf('B'), 'unbekannt liest nicht neu');
    Assert.AreEqual(1, mReads);
    mNow := IncSecond(mNow, 2);
    Assert.AreEqual('Stand 2', mCommands.CaptionOf('A'), 'alt');
    mNow := IncHour(mNow, -3);
    Assert.AreEqual('Stand 3', mCommands.CaptionOf('A'), 'Uhr zurückgestellt');
  finally
    mCommands.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCommandCaptionsTests);

end.
