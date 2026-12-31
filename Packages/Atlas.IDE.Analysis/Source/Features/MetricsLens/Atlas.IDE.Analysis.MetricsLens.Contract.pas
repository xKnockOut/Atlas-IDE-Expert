/// <summary>Vertrag der Code Lens mit Code-Metriken: Werte der aktiven Datei und Beschriftung einer Zeile.</summary>
/// <remarks>
/// Vertrag der Code Lens mit Code-Metriken (#66, #1756): IAtlasMetricsLensCaptions hält die zuletzt abgerufenen Werte,
/// beschriftet eine Zeile und erkennt sie im geänderten Text wieder. Die Lens
/// (Atlas.IDE.Analysis.MetricsLens.Hosting.Lens) sieht nur dieses Interface; die Umsetzung
/// (Atlas.IDE.Analysis.MetricsLens.Providers.Captions) reicht die Shell herein.</remarks>
unit Atlas.IDE.Analysis.MetricsLens.Contract;

interface

type
  IAtlasMetricsLensCaptions = interface
    ['{C7A1D3E8-5B42-4F96-9E0D-62B8F41A7C35}']
    /// <summary>Zuletzt abgerufene Werte übernehmen: AFileName ist ihre Datei; False ohne Werte.</summary>
    function Read(out AFileName: string): Boolean;
    /// <summary>True, wenn Metriken an sind und die übernommenen Werte mindestens eine Lens ergeben.</summary>
    function Available: Boolean;
    /// <summary>Lens in Zeile ALine (0-basiert): die Methode, deren Kopf dort steht, sonst die Kennzahlen des
    /// Aufbaus (#939; Member und Vererbungstiefe über der Klasse, Zeilen über dem Unit-Namen, Units im uses über
    /// uses). AName ist der Anker (Name der Methode, Klasse, Unit bzw. „uses“), AOver: ein Wert über dem
    /// Grenzwert. False ohne Lens in der Zeile.</summary>
    function LensAt(ALine: Integer; out AName, AText: string; out AOver: Boolean): Boolean;
    /// <summary>True, wenn ALine den letzten Teil von AName als Bezeichner enthält (die Lens steht noch an
    /// ihrer Methode, auch wenn der Text seit dem Abruf verschoben ist).</summary>
    function LineMatches(const ALine, AName: string): Boolean;
  end;

implementation

end.
