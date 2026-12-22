/// <summary>GDI- und USER-Objekte sowie Adressraum der IDE: Werte, Grenzen, Text fürs Protokoll und Meldungen über
/// Fenster und Module, deren Handles beobachtet werden.</summary>
/// <remarks>
/// Speicheranzeige der IDE (#4010), ohne Windows-Aufrufe:
/// - TAtlasGuiHandles: ein Messwert mit den Grenzen des Prozesses. Windows erlaubt je Prozess 10 000 GDI- und 10 000
///   USER-Objekte, wenn GDIProcessHandleQuota bzw. USERProcessHandleQuota nichts anderes sagen; an der Grenze zeichnet
///   die IDE schwarz und legt keine Fenster mehr an. LogText steht im Hängerbericht und im Diagnosepaket.
/// - TAtlasHandleEvents: Atlas-Dockfenster, Atlas-Dialoge und Module melden Öffnen und Schließen bzw. Laden und
///   Entladen; wer zuhört (Base im Diagnosemodus), misst den Unterschied. Ohne Zuhörer kostet eine Meldung nichts.
///   Namen sind feste Texte von Atlas (Titel des Dockfensters, Klasse des Dialogs, Kennung des Moduls), nie ein
///   Projekt- oder Unit-Name.
/// </remarks>
unit Atlas.Plugin.Diagnostics.GuiHandles;

interface

uses
  System.SysUtils;

type
  /// <summary>Messwert der IDE; Default = nicht gemessen.</summary>
  TAtlasGuiHandles = record
  public const
    /// <summary>Grenze je Prozess ohne Eintrag in der Registry.</summary>
    cDefaultLimit = 10000;
    /// <summary>Werte der Registry mit den Grenzen (unter Windows NT\CurrentVersion\Windows).</summary>
    cGdiQuota = 'GDIProcessHandleQuota';
    cUserQuota = 'USERProcessHandleQuota';
    /// <summary>Höchster Adressraum in MB, der als Grenze zählt: die 32-Bit-IDE hat höchstens 4 GB.</summary>
    cBoundedMb = 4096;
  public
    Gdi: Integer;
    User: Integer;
    GdiLimit: Integer;
    UserLimit: Integer;
    UsedMb: Int64;
    TotalMb: Int64;
    LargestFreeMb: Int64;
    /// <summary>Grenzen aus AReader (Name des Werts, 0 ohne Eintrag); ohne brauchbaren Eintrag cDefaultLimit.
    /// </summary>
    procedure ReadLimits(const AReader: TFunc<string, Integer>);
    /// <summary>Hat eine Messung stattgefunden? Eine IDE ohne ein einziges Objekt gibt es nicht.</summary>
    function Measured: Boolean;
    /// <summary>Hat der Adressraum eine Grenze, die sich zu nennen lohnt (32-Bit-IDE)?</summary>
    function Bounded: Boolean;
    /// <summary>GDI-Objekte in Prozent der Grenze, abgerundet; 0 ohne Grenze.</summary>
    function GdiPercent: Integer;
    /// <summary>USER-Objekte in Prozent der Grenze, abgerundet; 0 ohne Grenze.</summary>
    function UserPercent: Integer;
    /// <summary>Der höhere der beiden Anteile.</summary>
    function WorstPercent: Integer;
    /// <summary>Stand in einer Zeile für Hängerbericht, Protokoll und Diagnosepaket, z. B.
    /// „GDI 9 412/10 000 · USER 2 455/10 000 · Adressraum 3,1/4,0 GB“; '' ohne Messung.</summary>
    function LogText: string;
    /// <summary>AValue mit Tausendertrennung, deutsch „8 214“, mit AEnglish „8,214“.</summary>
    class function Number(AValue: Integer; AEnglish: Boolean): string; static;
    /// <summary>AMb in GB mit einer Nachkommastelle, deutsch „2,9“, mit AEnglish „2.9“.</summary>
    class function Gigabytes(AMb: Int64; AEnglish: Boolean): string; static;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Wessen Handles beobachtet werden: ein Atlas-Fenster (Dockfenster, Dialog) oder ein Atlas-Modul.
  /// </summary>
  TAtlasHandleOwner = (Window, Module);
{$SCOPEDENUMS OFF}

  /// <summary>AName wird geöffnet bzw. geladen (AOpening) oder ist geschlossen bzw. entladen.</summary>
  TAtlasHandleEvent = reference to procedure(AOwner: TAtlasHandleOwner; AName: string; AOpening: Boolean);

  /// <summary>Meldungen über Fenster und Module; nur im Hauptthread.</summary>
  TAtlasHandleEvents = class
  private
    class var FOnEvent: TAtlasHandleEvent;
    /// <summary>Reicht die Meldung weiter. Ein Fehler des Zuhörers bleibt hier und steht nur im Protokoll: Er schaltet
    /// keine Funktion ab, und die Meldung läuft auch bei abgeschaltetem Statusfeld.</summary>
    class procedure Notify(AOwner: TAtlasHandleOwner; const AName: string; AOpening: Boolean); static;
  public
    /// <summary>Vor dem Anlegen des Fensters bzw. beim Anmelden des Moduls AName.</summary>
    class procedure Opening(AOwner: TAtlasHandleOwner; const AName: string); static;
    /// <summary>Nach dem Verstecken oder Freigeben des Fensters bzw. nach dem Abmelden des Moduls AName.</summary>
    class procedure Closed(AOwner: TAtlasHandleOwner; const AName: string); static;
    /// <summary>Zuhörer; setzt die Kompositionswurzel von Base, nil ohne.</summary>
    class property OnEvent: TAtlasHandleEvent read FOnEvent write FOnEvent;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Diagnostics.Guard;

const
  cPercent = 100;
  // Größte Grenze, die Windows annimmt.
  cHighestLimit = 65536;
  cMbPerGb = 1024;
  cLogHandles = 'GDI %s/%s · USER %s/%s';
  cLogBounded = ' · Adressraum %s/%s GB'; // german-ok: Protokollzeile
  cLogUnbounded = ' · Adressraum %s GB'; // german-ok: Protokollzeile
  cLogFailed = 'Handles von %s nicht gemessen: %s'; // german-ok: Protokollzeile

/// <summary>Trennzeichen der Sprache: deutsch Leerzeichen und Komma, englisch Komma und Punkt.</summary>
function Separators(AEnglish: Boolean): TFormatSettings;
begin
  Result := TFormatSettings.Invariant;
  if not AEnglish then
  begin
    Result.ThousandSeparator := ' ';
    Result.DecimalSeparator := ',';
  end;
end;

{ TAtlasGuiHandles }

procedure TAtlasGuiHandles.ReadLimits(const AReader: TFunc<string, Integer>);

  function Limit(const AName: string): Integer;
  begin
    Result := AReader(AName);
    if (Result <= 0) or (Result > cHighestLimit) then
    begin
      Result := cDefaultLimit;
    end;
  end;

begin
  GdiLimit := Limit(cGdiQuota);
  UserLimit := Limit(cUserQuota);
end;

function TAtlasGuiHandles.Measured: Boolean;
begin
  Result := (Gdi > 0) or (User > 0);
end;

function TAtlasGuiHandles.Bounded: Boolean;
begin
  Result := (TotalMb > 0) and (TotalMb <= cBoundedMb);
end;

/// <summary>AValue in Prozent von ALimit, abgerundet; 0 ohne Grenze.</summary>
function PercentOf(AValue, ALimit: Integer): Integer;
begin
  Result := 0;
  if ALimit > 0 then
  begin
    Result := AValue * cPercent div ALimit;
  end;
end;

function TAtlasGuiHandles.GdiPercent: Integer;
begin
  Result := PercentOf(Gdi, GdiLimit);
end;

function TAtlasGuiHandles.UserPercent: Integer;
begin
  Result := PercentOf(User, UserLimit);
end;

function TAtlasGuiHandles.WorstPercent: Integer;
begin
  Result := Max(GdiPercent, UserPercent);
end;

function TAtlasGuiHandles.LogText: string;
begin
  Result := '';
  if not Measured then
  begin
    Exit;
  end;
  Result := Format(cLogHandles, [Number(Gdi, False), Number(GdiLimit, False), Number(User, False),
    Number(UserLimit, False)]);
  if Bounded then
  begin
    Result := Result + Format(cLogBounded, [Gigabytes(UsedMb, False), Gigabytes(TotalMb, False)]);
  end
  else if UsedMb > 0 then
  begin
    Result := Result + Format(cLogUnbounded, [Gigabytes(UsedMb, False)]);
  end;
end;

class function TAtlasGuiHandles.Number(AValue: Integer; AEnglish: Boolean): string;
var
  mValue: Double;
begin
  mValue := AValue;
  Result := FormatFloat('#,##0', mValue, Separators(AEnglish));
end;

class function TAtlasGuiHandles.Gigabytes(AMb: Int64; AEnglish: Boolean): string;
var
  mValue: Double;
begin
  mValue := AMb / cMbPerGb;
  Result := FormatFloat('0.0', mValue, Separators(AEnglish));
end;

{ TAtlasHandleEvents }

class procedure TAtlasHandleEvents.Notify(AOwner: TAtlasHandleOwner; const AName: string; AOpening: Boolean);
var
  mEvent: TAtlasHandleEvent;
begin
  mEvent := FOnEvent;
  if not Assigned(mEvent) then
  begin
    Exit;
  end;
  try
    mEvent(AOwner, AName, AOpening);
  except
    on E: Exception do
    begin
      TAtlasGuard.Log(Format(cLogFailed, [AName, TAtlasGuard.ErrorText(E)]));
    end;
  end;
end;

class procedure TAtlasHandleEvents.Opening(AOwner: TAtlasHandleOwner; const AName: string);
begin
  Notify(AOwner, AName, True);
end;

class procedure TAtlasHandleEvents.Closed(AOwner: TAtlasHandleOwner; const AName: string);
begin
  Notify(AOwner, AName, False);
end;

end.
