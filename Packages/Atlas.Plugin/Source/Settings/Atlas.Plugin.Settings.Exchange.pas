/// <summary>Ablage der Plugin-Einstellungen: gemeinsamer Weg von Laden und Speichern und Hilfen für mehrere
/// Bereiche.</summary>
/// <remarks>
/// Ablage der Plugin-Einstellungen (#227): Lese- und Schreibschnittstelle, der gemeinsame Weg von Laden und
/// Speichern (TAtlasSettingsExchange) und Hilfen, die mehrere Bereiche brauchen. Die Ablage selbst kommt als
/// TAtlasSettingsIo (Methodenreferenzen); Atlas.Plugin.Settings.StoreIo baut sie aus IAtlasSettingsStore (#2929).
/// </remarks>
unit Atlas.Plugin.Settings.Exchange;

interface

const
  /// <summary>Werte von bookmarks.quick.scope (#1104) in der Reihenfolge der Optionsseite.</summary>
  cAtlasQuickBookmarkScopes: array[0..1] of string = ('project', 'file');
  /// <summary>Werte von editor.methodPlacement (#660, grouped #1834) in der Reihenfolge der Auswahl.</summary>
  cAtlasMethodPlacements: array[0..3] of string = ('grouped', 'declaration', 'alphabetical', 'off');
  /// <summary>Werte von editor.regionFolds (#1814) in der Reihenfolge der Auswahl auf der Optionsseite und von
  /// TAtlasRegionFoldMode (Atlas.IDE.Editor.Folds.Contract).</summary>
  cAtlasRegionFoldModes: array[0..3] of string = ('keep', 'collapse', 'expand', 'off');
  /// <summary>Höchstlänge der Texte unter issues.* (#765).</summary>
  cMaxIssuesText = 200;
  /// <summary>Werte von taskRunner.beforeBuild (#900) wie TAtlasTasks.cBeforeBuildNames (Modul Build), in der
  /// Reihenfolge der Auswahl im Optionsdialog; Atlas.Plugin kennt das Modul Build nicht (#1455), der Test hält beide
  /// gleich.</summary>
  cTasksBeforeBuildNames: array[0..2] of string = ('off', 'warn', 'block');
  /// <summary>Werte von build.stopRunningProgram (#551) wie TAtlasRunningProgram.cModeNames (Modul Build), in der
  /// Reihenfolge der Auswahl im Optionsdialog; Atlas.Plugin kennt das Modul Build nicht (#1455), der Test hält beide
  /// gleich.</summary>
  cStopRunningProgramNames: array[0..2] of string = ('ask', 'always', 'never');
  /// <summary>Werte von dialogs.versionInfo.autoIncrement (#790) wie TAtlasVersionAutoMode (Modul Build), in der
  /// Reihenfolge der Auswahl im Optionsdialog; Atlas.Plugin kennt das Modul Build nicht (#1455), der Test hält beide
  /// gleich.</summary>
  cVersionAutoIncrementNames: array[0..2] of string = ('off', 'release', 'always');
  /// <summary>Werte von build.tabMarkers (#563) wie TAtlasTabMarks.cModeNames, in der Reihenfolge der Auswahl im
  /// Optionsdialog; der erste ist die Vorgabe und gilt für Unbekanntes. Der Test hält beide gleich.</summary>
  cBuildTabMarkerNames: array[0..2] of string = ('all', 'compiler', 'off');
  /// <summary>Werte von build.autoRebuild (#569) wie TAtlasRebuildMode (Modul Build), in der Reihenfolge der Auswahl im
  /// Optionsdialog; der erste ist die Vorgabe und gilt für Unbekanntes. Der Test hält beide gleich.</summary>
  cAutoRebuildNames: array[0..2] of string = ('ask', 'always', 'never');
  /// <summary>Werte von build.twin.trigger (#2303) wie TAtlasTwinTrigger (Modul Build), in der Reihenfolge der Auswahl
  /// im Optionsdialog; der erste ist die Vorgabe und gilt für Unbekanntes. Der Test hält beide gleich.</summary>
  cBuildTwinTriggerNames: array[0..2] of string = ('manual', 'commit', 'idle');
  /// <summary>Werte von build.twin.way (#2303) wie --build-way des Servers, in der Reihenfolge der Auswahl im
  /// Optionsdialog, die zweite IDE zuletzt; der erste ist die Vorgabe und gilt für Unbekanntes.</summary>
  cBuildTwinWayNames: array[0..2] of string = ('auto', 'compiler', 'ide');

type
  TAtlasSettingsReadInteger = reference to function(const AName: string; ADefault: Integer): Integer;
  TAtlasSettingsWriteInteger = reference to procedure(const AName: string; AValue: Integer);
  TAtlasSettingsReadString = reference to function(const AName, ADefault: string): string;
  TAtlasSettingsWriteString = reference to procedure(const AName, AValue: string);

  /// <summary>Ablage der Einstellungen als Lese- und Schreibfunktionen; fehlt ein Wert, liefern die
  /// Lesefunktionen ADefault.</summary>
  TAtlasSettingsIo = record
    ReadInteger: TAtlasSettingsReadInteger;
    WriteInteger: TAtlasSettingsWriteInteger;
    ReadString: TAtlasSettingsReadString;
    WriteString: TAtlasSettingsWriteString;
  end;

  /// <summary>Liest oder schreibt Einstellungen über eine Ablage: Laden und Speichern eines Bereichs
  /// gehen über dieselbe Liste (Exchange), damit Name und Art jedes Werts nur einmal stehen.</summary>
  TAtlasSettingsExchange = record
  private
    FStore: TAtlasSettingsIo;
    FWriting: Boolean;
  public
    /// <summary>Liest; fehlt ein Wert in AStore, bleibt der bisherige (die Vorgabe).</summary>
    class function Reader(const AStore: TAtlasSettingsIo): TAtlasSettingsExchange; static;
    /// <summary>Schreibt jeden Wert nach AStore.</summary>
    class function Writer(const AStore: TAtlasSettingsIo): TAtlasSettingsExchange; static;
    /// <summary>Wahrheitswert unter AName (abgelegt als 0/1).</summary>
    procedure Flag(const AName: string; var AValue: Boolean);
    /// <summary>Ganze Zahl unter AName.</summary>
    procedure Number(const AName: string; var AValue: Integer);
    /// <summary>Text unter AName.</summary>
    procedure Text(const AName: string; var AValue: string);
    /// <summary>Text unter AName ohne Leerraum am Rand; beim Schreiben bleibt AValue unverändert.</summary>
    procedure TrimmedText(const AName: string; var AValue: string);
    /// <summary>Die Ablage, für Werte mit eigenem Übergang (z. B. umbenannte Namen).</summary>
    property Store: TAtlasSettingsIo read FStore;
    /// <summary>True beim Speichern, False beim Laden.</summary>
    property Writing: Boolean read FWriting;
  end;

/// <summary>Ohne Zeilenumbrüche und Steuerzeichen, höchstens cMaxIssuesText Zeichen; ATrim kürzt Leerraum am Rand.
/// </summary>
function NormalizedIssuesText(const AText: string; ATrim: Boolean): string;
/// <summary>AText mit Leerzeichen statt Steuerzeichen (unter #32, auch Zeilenumbrüche).</summary>
function ControlCharsAsSpaces(const AText: string): string;
/// <summary>AValue, wenn er (ohne Groß-/Kleinschreibung) unter AAllowed steht, in deren Schreibweise;
/// sonst der erste erlaubte Wert.</summary>
function Choice(const AValue: string; const AAllowed: array of string): string;
/// <summary>1 für True, 0 für False (Ablage der Wahrheitswerte).</summary>
function BoolValue(AValue: Boolean): Integer;

implementation

uses
  System.SysUtils;

function NormalizedIssuesText(const AText: string; ATrim: Boolean): string;
begin
  Result := ControlCharsAsSpaces(AText);
  if ATrim then
  begin
    Result := Trim(Result);
  end;
  if Length(Result) > cMaxIssuesText then
  begin
    Result := Copy(Result, 1, cMaxIssuesText);
  end;
end;

function ControlCharsAsSpaces(const AText: string): string;
var
  mIndex: Integer;
begin
  Result := AText;
  for mIndex := 1 to Length(Result) do
  begin
    if Result[mIndex] < ' ' then
    begin
      Result[mIndex] := ' ';
    end;
  end;
end;

function Choice(const AValue: string; const AAllowed: array of string): string;
var
  mItem: string;
begin
  for mItem in AAllowed do
  begin
    if SameText(Trim(AValue), mItem) then
    begin
      Exit(mItem);
    end;
  end;
  Result := AAllowed[0];
end;

function BoolValue(AValue: Boolean): Integer;
begin
  if AValue then
  begin
    Result := 1;
  end
  else
  begin
    Result := 0;
  end;
end;

{ TAtlasSettingsExchange }

class function TAtlasSettingsExchange.Reader(const AStore: TAtlasSettingsIo): TAtlasSettingsExchange;
begin
  Result.FStore := AStore;
  Result.FWriting := False;
end;

class function TAtlasSettingsExchange.Writer(const AStore: TAtlasSettingsIo): TAtlasSettingsExchange;
begin
  Result.FStore := AStore;
  Result.FWriting := True;
end;

procedure TAtlasSettingsExchange.Flag(const AName: string; var AValue: Boolean);
begin
  if FWriting then
  begin
    FStore.WriteInteger(AName, BoolValue(AValue));
  end
  else
  begin
    AValue := FStore.ReadInteger(AName, BoolValue(AValue)) <> 0;
  end;
end;

procedure TAtlasSettingsExchange.Number(const AName: string; var AValue: Integer);
begin
  if FWriting then
  begin
    FStore.WriteInteger(AName, AValue);
  end
  else
  begin
    AValue := FStore.ReadInteger(AName, AValue);
  end;
end;

procedure TAtlasSettingsExchange.Text(const AName: string; var AValue: string);
begin
  if FWriting then
  begin
    FStore.WriteString(AName, AValue);
  end
  else
  begin
    AValue := FStore.ReadString(AName, AValue);
  end;
end;

procedure TAtlasSettingsExchange.TrimmedText(const AName: string; var AValue: string);
begin
  if FWriting then
  begin
    FStore.WriteString(AName, Trim(AValue));
  end
  else
  begin
    AValue := Trim(FStore.ReadString(AName, AValue));
  end;
end;

end.
