/// <summary>Beschriftungen der Befehlspalette für Knöpfe und Auswahl eigener Kacheln.</summary>
/// <remarks>
/// Eigene Kacheln der Willkommensseite (#3807). Die Liste der Palette zu bauen fragt jede Aktion der IDE; eine Kachel
/// mit vielen Knöpfen fragt aber für jeden Knopf. Deshalb gilt eine gelesene Liste einige Sekunden.</remarks>
unit Atlas.IDE.Welcome.Core.CommandCaptions;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract;

type
  /// <summary>Beschriftungen der Befehlspalette, höchstens fünf Sekunden alt.</summary>
  TAtlasOwnTileCommandCaptions = class
  private
    FList: TFunc<TArray<TAtlasCommand>>;
    FNow: TFunc<TDateTime>;
    FCommands: TArray<TAtlasCommand>;
    FReadAt: TDateTime;
    FKnown: Boolean;
    /// <summary>Liste neu lesen, wenn sie fehlt oder zu alt ist.</summary>
    procedure Update;
  public
    /// <summary>AList liefert die Befehle, ANow die Zeit.</summary>
    constructor Create(const AList: TFunc<TArray<TAtlasCommand>>; const ANow: TFunc<TDateTime>);
    /// <summary>Beschriftung ACaption aus der Palette ohne Tastenmarke, „...“ und „Atlas: “.</summary>
    class function Plain(const ACaption: string): string; static;
    /// <summary>Beschriftung des Befehls AId wie bei Plain; '' für unbekannte.</summary>
    function CaptionOf(const AId: string): string;
  end;

implementation

uses
  System.DateUtils,
  Atlas.Plugin.Commands.Palette;

const
  /// <summary>So lange gilt die Liste der Befehle (Sekunden).</summary>
  cKeepSeconds = 5;
  /// <summary>Vorsatz der Atlas-Befehle in der Palette.</summary>
  cPrefix = 'Atlas: ';

{ TAtlasOwnTileCommandCaptions }

constructor TAtlasOwnTileCommandCaptions.Create(const AList: TFunc<TArray<TAtlasCommand>>;
  const ANow: TFunc<TDateTime>);
begin
  inherited Create;
  FList := AList;
  FNow := ANow;
end;

procedure TAtlasOwnTileCommandCaptions.Update;
var
  mNow: TDateTime;
begin
  mNow := FNow();
  // SecondsBetween zählt ohne Vorzeichen: Nach dem Zurückstellen der Uhr gilt die Liste ebenso als alt.
  if FKnown and (SecondsBetween(mNow, FReadAt) < cKeepSeconds) then
  begin
    Exit;
  end;
  FCommands := FList();
  FReadAt := mNow;
  FKnown := True;
end;

class function TAtlasOwnTileCommandCaptions.Plain(const ACaption: string): string;
begin
  Result := TAtlasCommandPalette.CleanCaption(ACaption).Trim;
  if Result.StartsWith(cPrefix, True) then
  begin
    Result := Result.Substring(Length(cPrefix)).Trim;
  end;
end;

function TAtlasOwnTileCommandCaptions.CaptionOf(const AId: string): string;
var
  mCommand: TAtlasCommand;
begin
  Result := '';
  if AId = '' then
  begin
    Exit;
  end;
  Update;
  for mCommand in FCommands do
  begin
    if SameText(mCommand.Id, AId) then
    begin
      Result := Plain(mCommand.Caption);
      Break;
    end;
  end;
end;

end.
