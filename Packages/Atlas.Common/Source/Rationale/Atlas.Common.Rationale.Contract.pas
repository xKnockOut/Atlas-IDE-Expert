/// <summary>Contract des Features Begründungen (#1123): Kommentare wie WHY, HACK oder RATIONALE, die erklären, warum
/// Code so gebaut ist.</summary>
/// <remarks>
/// Contract des Features Begründungen (#1123): Kommentare, die erklären, warum
/// Code so gebaut ist, etwa
///   // WHY: Delphi 12 kennt keinen if-Ausdruck.
///   // HACK: Umgeht QC 12345, bis der Fix in der RTL ist.
///   { RATIONALE: siehe ADR-0007 }
/// Eine Begründung beginnt mit einer Marke (Vorgabe NOTE, WHY, HACK, IMPORTANT,
/// RATIONALE; Einstellung hints.rationaleMarkers, Groß-/Kleinschreibung egal).
/// Danach folgt ein Doppelpunkt; ohne Doppelpunkt zählt die Marke nur in
/// Großbuchstaben ("// NOTE das …"), damit gewöhnliche Sätze keine Einträge
/// werden. Wie Kommentare einer Deklaration zugeordnet werden, steht in
/// Atlas.Common.Rationale.Scanner.
///
/// Der Index speichert alle Kommentare mit einer möglichen Marke
/// (TRationale.Encode); erst die Anzeige filtert nach den eingestellten Marken
/// (TRationale.Filter). So wirkt eine
/// neue Marke ohne neues Indizieren. TODO und FIXME gehören zur TODO-Übersicht
/// (#68) und erscheinen hier nie, auch wenn sie in den Marken stehen.
///
/// Verweise im Text (TRationaleLink) findet Atlas.Common.Rationale.References:
/// ADR-0007 bzw. ADR 7 auf eine Architekturentscheidung im Ordner
/// hints.adrFolder, #312 auf ein Issue, URLs.</remarks>
unit Atlas.Common.Rationale.Contract;

interface

type
  /// <summary>Eine Begründung.</summary>
  TRationaleEntry = record
    /// <summary>Marke in Großbuchstaben, z. B. WHY.</summary>
    Marker: string;
    /// <summary>Text nach der Marke, Leerraum zusammengefasst, höchstens TRationale.cMaxText Zeichen.</summary>
    Text: string;
    /// <summary>Zeile des Kommentars (0-basiert).</summary>
    Line: Integer;
    /// <summary>Begründung mit Marke AMarker (etwa WHY), Text AText und Zeile ALine.</summary>
    class function Create(const AMarker, AText: string; ALine: Integer): TRationaleEntry; static;
  end;

  {$SCOPEDENUMS ON}
  TRationaleLinkKind = (Adr, Issue, Url);
  {$SCOPEDENUMS OFF}

  /// <summary>Verweis im Text einer Begründung.</summary>
  TRationaleLink = record
    Kind: TRationaleLinkKind;
    /// <summary>Anfang im Text (0-basiert) und Länge des Verweises, z. B. "ADR-0007".</summary>
    Start: Integer;
    Length: Integer;
    /// <summary>Adr und Issue: Nummer ohne führende Nullen ("7", "312"); Url: die Adresse.</summary>
    Key: string;
  end;

implementation

{ TRationaleEntry }

class function TRationaleEntry.Create(const AMarker, AText: string; ALine: Integer): TRationaleEntry;
begin
  Result.Marker := AMarker;
  Result.Text := AText;
  Result.Line := ALine;
end;

end.
