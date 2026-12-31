/// <summary>Anzeigename des Windows-Kontos für den Gruß, einmal im Hintergrund nachgeschlagen und dann
/// behalten.</summary>
/// <remarks>
/// Anzeigename des Windows-Kontos für den Gruß im Kopf der Willkommensseite:
/// GetUserNameEx(NameDisplay) fragt bei einem Domänenkonto den Domänencontroller. Im Firmennetz dauert das einige
/// 10 ms, ohne Verbindung zum Controller (VPN, Netz weg) Sekunden. Der Kopf füllt sich bei jeder Änderung im
/// Statusfeld neu, also mindestens alle 5 s; im Hauptthread gefragt, wartete die IDE jedes Mal darauf (gemessen
/// 20 bis 90 ms, einmal 8,3 s).
/// - Der Name ändert sich während der Sitzung nicht: Er wird beim ersten Bedarf einmal im Hintergrund
///   nachgeschlagen und dann behalten.
/// - Bis die Antwort da ist, und wenn sie scheitert, ist Name leer; der Gruß nimmt dann den Kontonamen.
/// - Kommt ein Name, meldet AChanged im Hauptthread, damit der Kopf ihn zeigt.
/// - Freigeben wartet eine laufende Abfrage ab (TAtlasBackgroundRequest); danach meldet nichts mehr.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Welcome.Core.AccountName;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.BackgroundRequest;

type
  TAtlasWelcomeAccountName = class
  private
    FLookup: TFunc<string>;
    FChanged: TProc;
    FRequest: TAtlasBackgroundRequest;
    FName: string;
    FAsked: Boolean;
    /// <summary>Startet die einmalige Abfrage des Namens im Hintergrund; das Ergebnis übernimmt der
    /// Hauptthread.</summary>
    procedure Ask;
  public
    /// <summary>ALookup: liefert den Anzeigenamen ('' = keiner), läuft im Hintergrund; AChanged: ein Name ist
    /// gekommen (Hauptthread).</summary>
    constructor Create(const ALookup: TFunc<string>; const AChanged: TProc);
    destructor Destroy; override;
    /// <summary>Nachschlagen des Anzeigenamens bei Windows für Create; läuft im Hintergrund.</summary>
    class function WindowsLookup: TFunc<string>; static;
    /// <summary>Anzeigename; '' solange er nicht bekannt ist. Der erste Aufruf startet die Abfrage.</summary>
    function Name: string;
  end;

implementation

uses
  {$IFDEF MSWINDOWS}
  Winapi.Windows,
  {$ENDIF}
  Atlas.Plugin.Diagnostics.Guard;

{$IFDEF MSWINDOWS}
const
  cNameDisplay = 3;

function GetUserNameExW(ANameFormat: Integer; ABuffer: PWideChar; var ASize: ULONG): BOOL; stdcall;
  external 'secur32.dll' name 'GetUserNameExW';

/// <summary>Anzeigename des Windows-Kontos; fragt bei Domänenkonten den Domänencontroller.</summary>
function DisplayName: string;
var
  mSize: ULONG;
  mBuffer: array[0..255] of WideChar;
begin
  // Puffer leeren und nur die gemeldete Länge übernehmen: Bei lokalen Konten meldet die Funktion teils
  // Erfolg, ohne etwas zu schreiben; der Puffer enthielte sonst Speicherreste.
  FillChar(mBuffer, SizeOf(mBuffer), 0);
  mSize := Length(mBuffer);
  Result := '';
  if GetUserNameExW(cNameDisplay, @mBuffer[0], mSize) and (mSize > 0) and (mSize < ULONG(Length(mBuffer))) then
  begin
    SetString(Result, PWideChar(@mBuffer[0]), mSize);
  end;
  Result := Trim(Result);
end;
{$ELSE}
/// <summary>Außerhalb von Windows gibt es keinen Anzeigenamen.</summary>
function DisplayName: string;
begin
  Result := '';
end;
{$ENDIF}

{ TAtlasWelcomeAccountName }

constructor TAtlasWelcomeAccountName.Create(const ALookup: TFunc<string>; const AChanged: TProc);
begin
  inherited Create;
  FLookup := ALookup;
  FChanged := AChanged;
  FRequest := TAtlasBackgroundRequest.Create(TAtlasFeature.WelcomePage);
end;

destructor TAtlasWelcomeAccountName.Destroy;
begin
  // Zuerst: wartet die Abfrage ab, die noch FLookup aufruft, und verwirft ihren Abschluss.
  FreeAndNil(FRequest);
  inherited;
end;

class function TAtlasWelcomeAccountName.WindowsLookup: TFunc<string>;
begin
  Result :=
    function: string
    begin
      Result := DisplayName;
    end;
end;

procedure TAtlasWelcomeAccountName.Ask;
var
  mFound: string;
  mLookup: TFunc<string>;
begin
  FAsked := True;
  mFound := '';
  mLookup := FLookup;
  FRequest.Start(
    procedure
    begin
      // Im Hintergrund; mFound liest erst der Abschluss im Hauptthread.
      mFound := Trim(mLookup());
    end,
    procedure(AOk: Boolean; const AError: string)
    begin
      if not AOk or (mFound = '') then
      begin
        Exit;
      end;
      FName := mFound;
      if Assigned(FChanged) then
      begin
        FChanged();
      end;
    end);
end;

function TAtlasWelcomeAccountName.Name: string;
begin
  if not FAsked and Assigned(FLookup) then
  begin
    Ask;
  end;
  Result := FName;
end;

end.
