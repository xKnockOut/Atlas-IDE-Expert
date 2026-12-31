/// <summary>Karte „Entdecken“: wann ein Tipp zuletzt benutzt wurde.</summary>
/// <remarks>
/// Altersangabe der Karte „Entdecken“ (#757), ohne VCL und Open Tools API. Welcher Tipp an der Reihe ist und wie oft er
/// benutzt wurde, entscheidet der Host (Atlas.IDE.Welcome.Core.TipQueue).</remarks>
unit Atlas.IDE.Welcome.Page.Internals.Discover;

interface

uses
  Atlas.IDE.Welcome.Page.Contract;

type
  /// <summary>Alter der letzten Nutzung eines Tipps.</summary>
  TAtlasDiscoverAges = class
  public
    /// <summary>„Zuletzt vor …“ nach Kalendertagen; ALastUsed = 0 heißt nie.</summary>
    class function AgeOf(ALastUsed, ANow: TDateTime): TAtlasDiscoverAge; static;
    /// <summary>Alter der letzten Nutzung ALastUsed bei ATotal gezählten Aufrufen; ohne Zählung (ATracking) kein
    /// Hinweis.</summary>
    class function UsageAge(ATracking: Boolean; ATotal: Integer; ALastUsed, ANow: TDateTime): TAtlasDiscoverAge; static;
  end;

implementation

const
  /// <summary>Unter so vielen Tagen zählt das Alter in Tagen, darunter in Wochen.</summary>
  cDaysShownAsDays = 14;
  /// <summary>Unter so vielen Tagen zählt das Alter in Wochen.</summary>
  cDaysShownAsWeeks = 60;
  cDaysPerWeek = 7;
  /// <summary>Grob gerechnet: Für „vor n Monaten“ genügt ein Monat zu 30 Tagen.</summary>
  cDaysPerMonth = 30;
  cDaysPerYear = 365;

{ TAtlasDiscoverAges }

class function TAtlasDiscoverAges.AgeOf(ALastUsed, ANow: TDateTime): TAtlasDiscoverAge;
var
  mDays: Integer;
begin
  if ALastUsed <= 0 then
  begin
    Exit(TAtlasDiscoverAge.Create(TAtlasDiscoverAgeKind.Never, 0));
  end;
  // Kalendertage: gestern 23 Uhr ist „gestern“, auch wenn erst eine Stunde vergangen ist.
  mDays := Trunc(ANow) - Trunc(ALastUsed);
  if mDays <= 0 then
  begin
    Result := TAtlasDiscoverAge.Create(TAtlasDiscoverAgeKind.Today, 0);
  end
  else if mDays = 1 then
  begin
    Result := TAtlasDiscoverAge.Create(TAtlasDiscoverAgeKind.Yesterday, 1);
  end
  else if mDays < cDaysShownAsDays then
  begin
    Result := TAtlasDiscoverAge.Create(TAtlasDiscoverAgeKind.Days, mDays);
  end
  else if mDays < cDaysShownAsWeeks then
  begin
    Result := TAtlasDiscoverAge.Create(TAtlasDiscoverAgeKind.Weeks, mDays div cDaysPerWeek);
  end
  else if mDays < cDaysPerYear then
  begin
    Result := TAtlasDiscoverAge.Create(TAtlasDiscoverAgeKind.Months, mDays div cDaysPerMonth);
  end
  else
  begin
    Result := TAtlasDiscoverAge.Create(TAtlasDiscoverAgeKind.Years, mDays div cDaysPerYear);
  end;
end;

class function TAtlasDiscoverAges.UsageAge(ATracking: Boolean; ATotal: Integer; ALastUsed,
  ANow: TDateTime): TAtlasDiscoverAge;
begin
  // Ohne Zählung weiß Atlas nichts über die Nutzung: kein Hinweis.
  if not ATracking then
  begin
    Exit(TAtlasDiscoverAge.Create(TAtlasDiscoverAgeKind.None, 0));
  end;
  if (ATotal = 0) and (ALastUsed = 0) then
  begin
    Exit(TAtlasDiscoverAge.Create(TAtlasDiscoverAgeKind.Never, 0));
  end;
  if ALastUsed = 0 then
  begin
    // Gezählt, aber ohne Datum (ältere Datei): benutzt, Zeitpunkt unbekannt.
    Exit(TAtlasDiscoverAge.Create(TAtlasDiscoverAgeKind.None, 0));
  end;
  Result := AgeOf(ALastUsed, ANow);
end;

end.
