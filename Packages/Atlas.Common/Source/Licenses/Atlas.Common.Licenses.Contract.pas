/// <summary>Typen des Framework-Features Licenses für andere Features (#3615): Stufe, mit der die Lizenzregeln eine
/// Bibliothek einstufen.</summary>
/// <remarks>
/// Typen des Framework-Features Licenses, die andere Features über Contracts weiterreichen (#3615): die Stufe, mit der
/// die Lizenzregeln eines Projekts (sbom.licenses.deny und .review) eine Bibliothek einstufen. Die Auswertung selbst
/// steht in Atlas.Common.Licenses.Policy.</remarks>
unit Atlas.Common.Licenses.Contract;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Wie streng die Regeln eine Lizenz einstufen; je größer, desto strenger.</summary>
  TLicenseLevel = (Allowed, Review, Denied);

  /// <summary>Ergebnis für einen Lizenzausdruck: die Stufe, die Kennung, die sie bestimmt, und das Muster aus deny
  /// bzw. review, das auf sie zutrifft ('' bei Allowed).</summary>
  TLicenseVerdict = record
    Level: TLicenseLevel;
    Id: string;
    Pattern: string;
  end;

{$SCOPEDENUMS OFF}

implementation

end.
