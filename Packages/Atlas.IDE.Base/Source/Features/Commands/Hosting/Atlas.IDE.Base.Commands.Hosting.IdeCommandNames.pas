/// <summary>Zusätzliche Tasten für Befehle der IDE (keys.ideCommands): welche Aktion eine bekommen darf und welche
/// Zeile der Übersicht eine zugewiesene Taste zeigt.</summary>
/// <remarks>
/// Zusätzliche Tasten für Befehle der IDE (#3759), Teil ohne VCL und Open Tools
/// API. Die Einstellung keys.ideCommands hält je Aktion der IDE „Name=Taste“ im
/// Format von keys.commands (TAtlasCommandKeys); keys.assignIdeCommands
/// schaltet die Funktion ab. Die eingebaute Taste einer Aktion steht hier nie.
/// - Wanted liefert die Tasten, die gerade gelten sollen (abgeschaltet keine).
/// - TAtlasIdeCommandNames begleitet einen Lauf über die Aktionen der IDE: Take
///   nennt den Namen, unter dem eine Aktion eine Taste bekommen kann. Aktionen
///   verschiedener Besitzer dürfen gleich heißen; gefunden wird über den Namen
///   nur die erste, also ist auch nur sie zuweisbar. Mark kennzeichnet ihre
///   Zeilen (IdeCommand, Custom für die Taste von Atlas).
/// - AdditionalKey verhindert, dass eine Taste gespeichert wird, die der Befehl
///   schon selbst hat: Atlas trüge sie nie ein und könnte sie nicht entfernen.
/// </remarks>
unit Atlas.IDE.Base.Commands.Hosting.IdeCommandNames;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Commands.CustomKeys,
  Atlas.Plugin.Commands.KeyMap;

type
  /// <summary>Namen der Aktionen eines Laufs über die Aktionsliste der IDE.</summary>
  TAtlasIdeCommandNames = class
  private
    FEnabled: Boolean;
    FKeys: TArray<TAtlasCommandKey>;
    FSeen: TDictionary<string, Boolean>;
  public
    /// <summary>Neuer Lauf nach den Einstellungen ASettings.</summary>
    constructor Create(const ASettings: TAtlasPluginSettings);
    destructor Destroy; override;
    /// <summary>Tasten, die nach ASettings gelten sollen; abgeschaltet (keys.assignIdeCommands) keine.</summary>
    class function Wanted(const ASettings: TAtlasPluginSettings): TArray<TAtlasCommandKey>; static;
    /// <summary>Name, unter dem die nächste Aktion der Liste eine Taste bekommen kann; '' ohne Namen, bei einem
    /// schon gesehenen Namen (nur die erste Aktion wird gefunden) und abgeschaltet.</summary>
    function Take(const AName: string): string;
    /// <summary>Zeile AItem der Aktion ATaken (Ergebnis von Take) kennzeichnen: zuweisbar, und Custom, wenn ihre
    /// Taste die von Atlas ist. AOwnKey ist die eingebaute Taste der Aktion. Nur Zeilen der IDE; '' ändert
    /// nichts.</summary>
    procedure Mark(var AItem: TAtlasKeyItem; const ATaken: string; AOwnKey: Word);
    /// <summary>Zusätzliche Taste, die für die Zeile AItem zu speichern ist, wenn der Benutzer AKey wählt: 0, wenn
    /// der Befehl der IDE AKey schon selbst hat (eine seiner Zeilen in AItems ohne Custom), sonst AKey.</summary>
    class function AdditionalKey(const AItems: TArray<TAtlasKeyItem>; const AItem: TAtlasKeyItem;
      AKey: Word): Word; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasIdeCommandNames }

constructor TAtlasIdeCommandNames.Create(const ASettings: TAtlasPluginSettings);
begin
  inherited Create;
  FEnabled := ASettings.AssignIdeCommands;
  FKeys := Wanted(ASettings);
  FSeen := TDictionary<string, Boolean>.Create;
end;

destructor TAtlasIdeCommandNames.Destroy;
begin
  FSeen.Free;
  inherited;
end;

class function TAtlasIdeCommandNames.Wanted(const ASettings: TAtlasPluginSettings): TArray<TAtlasCommandKey>;
begin
  Result := nil;
  if ASettings.AssignIdeCommands then
  begin
    Result := TAtlasCommandKeys.Parse(ASettings.IdeCommandKeys);
  end;
end;

function TAtlasIdeCommandNames.Take(const AName: string): string;
var
  mKey: string;
begin
  Result := '';
  mKey := AnsiLowerCase(AName);
  if (mKey = '') or FSeen.ContainsKey(mKey) then
  begin
    Exit;
  end;
  FSeen.Add(mKey, True);
  if FEnabled then
  begin
    Result := AName;
  end;
end;

procedure TAtlasIdeCommandNames.Mark(var AItem: TAtlasKeyItem; const ATaken: string; AOwnKey: Word);
begin
  if (ATaken = '') or (AItem.Origin <> TAtlasKeyOrigin.Ide) then
  begin
    Exit;
  end;
  AItem.IdeCommand := ATaken;
  AItem.Custom := (AItem.ShortCut <> 0) and (AItem.ShortCut <> AOwnKey) and
    (TAtlasCommandKeys.KeyOf(FKeys, ATaken) = AItem.ShortCut);
end;

class function TAtlasIdeCommandNames.AdditionalKey(const AItems: TArray<TAtlasKeyItem>;
  const AItem: TAtlasKeyItem; AKey: Word): Word;
var
  mOther: TAtlasKeyItem;
begin
  Result := AKey;
  if AItem.IdeCommand = '' then
  begin
    Exit;
  end;
  for mOther in AItems do
  begin
    if (mOther.ShortCut = AKey) and not mOther.Custom and SameText(mOther.IdeCommand, AItem.IdeCommand) then
    begin
      Result := 0;
      Break;
    end;
  end;
end;

end.
