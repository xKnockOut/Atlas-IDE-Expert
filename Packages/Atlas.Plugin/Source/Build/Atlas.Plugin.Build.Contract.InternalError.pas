/// <summary>Werte der Hilfe bei internen Compilerfehlern: erkannte Meldung und Schritte, die meist helfen.</summary>
/// <remarks>
/// Werte der Hilfe bei internen Compilerfehlern (#566), ohne VCL und Open Tools API: die erkannte Meldung und die
/// Schritte, die meist helfen. Erkennung, Reihenfolge und Auswahl der Dateien stehen in
/// Atlas.Plugin.Build.InternalError.
/// </remarks>
unit Atlas.Plugin.Build.Contract.InternalError;

interface

type
  {$SCOPEDENUMS ON}
  TAtlasInternalErrorKind = (Internal, OutOfMemory);

  /// <summary>Schritte, die bei einem internen Compilerfehler meist helfen, in der Reihenfolge der Vorgabe.</summary>
  TAtlasFixStep = (DeleteDcus, CleanBuild, RestartIde);
  {$SCOPEDENUMS OFF}

  TAtlasInternalError = record
    Kind: TAtlasInternalErrorKind;
    /// <summary>Code der Meldung, z. B. F2084; '' ohne.</summary>
    Code: string;
    Text: string;
    /// <summary>Datei der Meldung (die Unit, die der Compiler übersetzte); '' ohne.</summary>
    FileName: string;
    /// <summary>Name der Unit ohne Ordner und Endung; '' ohne Datei.</summary>
    UnitName: string;
  end;

implementation

end.
