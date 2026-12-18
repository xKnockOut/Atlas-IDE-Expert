/// <summary>Ergebnis des Vergleichs erwartet/erhalten, das Ablauf und Fenster teilen.</summary>
/// <remarks>
/// Ergebnis des Vergleichs erwartet/erhalten (#1871), das Ablauf und Fenster teilen.</remarks>
unit Atlas.IDE.Tests.Testing.Contract.Compare;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Art einer Zeile im Vergleich: gleich, geändert (beide Seiten), nur erwartet, nur erhalten.</summary>
  TAtlasCompareKind = (Same, Changed, Removed, Added);

  TAtlasCompareFormat = (Plain, Json, Xml);

  /// <summary>Wahl im Fenster der Vergleichsdateien (#1881).</summary>
  TAtlasTestsCompareChoice = (Close, Accept, GoToTest);

  /// <summary>Zeichen für sichtbaren Leerraum in den Zeilen des Vergleichs.</summary>
  TAtlasCompareMarks = record
  public const
    cTab = '→';
    cTrailingSpace = '·';
    cLineFeed = '↵';
    cCarriageReturn = '␍';
  end;

  /// <summary>Eine Zeile beider Seiten; ohne Zeile auf einer Seite ist HasLeft bzw. HasRight False (Lücke).
  /// </summary>
  TAtlasCompareRow = record
    Kind: TAtlasCompareKind;
    Left: string;
    Right: string;
    HasLeft: Boolean;
    HasRight: Boolean;
    /// <summary>Abweichender Bereich einer geänderten Zeile (0-basiert); Länge 0 = keiner.</summary>
    LeftStart: Integer;
    LeftLength: Integer;
    RightStart: Integer;
    RightLength: Integer;
  end;

  TAtlasCompareResult = record
    Rows: TArray<TAtlasCompareRow>;
    /// <summary>Beide Seiten als JSON bzw. XML eingerückt; Plain = unverändert.</summary>
    Format: TAtlasCompareFormat;
    ExpectedTruncated: Boolean;
    ActualTruncated: Boolean;
    /// <summary>Zeilen, die nicht gleich sind.</summary>
    function Differences: Integer;
  end;

implementation

{ Methoden }

function TAtlasCompareResult.Differences: Integer;
var
  mRow: TAtlasCompareRow;
begin
  Result := 0;
  for mRow in Rows do
  begin
    if mRow.Kind <> TAtlasCompareKind.Same then
    begin
      Inc(Result);
    end;
  end;
end;

end.
