/// <summary>Beispieldatei zur Karte „Atlas entdecken“ (#757): „Ausprobieren“ öffnet sie an der Stelle aus tips.json,
/// an der sich die gezeigte Funktion ausprobieren lässt. Übersetzt absichtlich nicht (Rabatt fehlt).</summary>
unit Entdecken;

// Beispiel zur Karte „Atlas entdecken“ (#757). „Ausprobieren“ setzt den
// Cursor an die passende Stelle; dann das angezeigte Tastenkürzel drücken:
//   Code-Aktionen          auf Rabatt in Gesamtpreis (unbekannter Name)
//   Auswahl erweitern      in Gesamtpreis, mehrmals hintereinander
//   Umbenennen             auf TKunde
//   Referenzen             auf Name
//   Implementierungen      auf IPreisliste.Preis
//   Typdefinition          auf AKunde in Beschriftung
//   Aufrufer               auf Gesamtpreis
//   Aufrufe                auf Beschriftung
//   Vorfahren              auf TStaffelpreise
//   Nachfahren             auf TStandardpreise
//   Vervollständigung      hinter „AKunde.“ in Beschriftung
//   Parameter-Hint         im Aufruf von Gesamtpreis in Beschriftung
//   Qualifizierter Name    auf TStaffelpreise.Preis
// Die Datei gehört zur Installation; Änderungen hier speichert man besser
// unter einem anderen Namen.

interface

type
  IPreisliste = interface
    /// <summary>Preis des Artikels AArtikel.</summary>
    function Preis(const AArtikel: string): Currency;
  end;

  TKunde = class
  private
    FName: string;
  public
    /// <summary>Kunde mit dem Namen AName.</summary>
    constructor Create(const AName: string);
    /// <summary>Name des Kunden, wie im Konstruktor übergeben.</summary>
    property Name: string read FName;
  end;

  TStandardpreise = class(TInterfacedObject, IPreisliste)
  public
    /// <summary>1,5 je Zeichen des Artikelnamens; TStaffelpreise gewährt darauf 10 % Nachlass.</summary>
    function Preis(const AArtikel: string): Currency; virtual;
  end;

  TStaffelpreise = class(TStandardpreise)
  public
    function Preis(const AArtikel: string): Currency; override;
  end;

/// <summary>Summe der Preise aus APreise für alle AArtikel, abzüglich Rabatt in Prozent. Rabatt ist absichtlich
/// nicht deklariert (Beispiel für Code-Aktionen); AKunde bleibt ungenutzt.</summary>
function Gesamtpreis(AKunde: TKunde; const APreise: IPreisliste; const AArtikel: array of string): Currency;
/// <summary>Name des Kunden und Gesamtpreis von Tee und Kaffee zu Staffelpreisen.</summary>
function Beschriftung(AKunde: TKunde): string;

implementation

uses
  System.SysUtils;

constructor TKunde.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
end;

function TStandardpreise.Preis(const AArtikel: string): Currency;
begin
  Result := Length(AArtikel) * 1.5;
end;

function TStaffelpreise.Preis(const AArtikel: string): Currency;
begin
  Result := inherited Preis(AArtikel) * 0.9;
end;

function Gesamtpreis(AKunde: TKunde; const APreise: IPreisliste; const AArtikel: array of string): Currency;
var
  Artikel: string;
begin
  Result := 0;
  for Artikel in AArtikel do
    Result := Result + APreise.Preis(Artikel);
  Result := Result * (1 - Rabatt / 100);
end;

function Beschriftung(AKunde: TKunde): string;
begin
  Result := AKunde.Name + ': ' + CurrToStr(Gesamtpreis(AKunde, TStaffelpreise.Create, ['Tee', 'Kaffee']));
end;

end.
