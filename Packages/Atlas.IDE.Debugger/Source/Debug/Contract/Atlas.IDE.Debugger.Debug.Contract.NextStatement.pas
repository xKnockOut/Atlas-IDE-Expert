/// <summary>„Nächste Anweisung hier“ als Datentypen, Verträge und Logik für das Hosting.</summary>
/// <remarks>
/// „Nächste Anweisung hier“ (#871) als Datentypen und Verträge für Logik und Hosting (#3093). Prüfen, Folge und
/// Zieladresse rechnet Atlas.IDE.Debugger.Debug.NextStatement; das Hosting erreicht das über TAtlasNextStatementLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.NextStatement;

interface

uses
  System.SysUtils;

type
  {$SCOPEDENUMS ON}
  /// <summary>Ergebnis der Prüfung eines Ziels.</summary>
  TAtlasNextStatementVerdict = (Allowed, SameLine, OutsideRoutine, NoCode, OtherBlock, ForHead);
  /// <summary>Folge des Setzens: keine, Zeilen laufen erneut, Zeilen werden übersprungen.</summary>
  TAtlasNextStatementEffect = (None, Rerun, Skip);
  {$SCOPEDENUMS OFF}

  /// <summary>Zielzeile Line (ab 0) in FileName, gesucht zwischen den Adressen der Routine FirstLine..LastLine.
  /// </summary>
  TAtlasNextStatementTarget = record
    FileName: string;
    Line: Integer;
    FirstLine: Integer;
    LastLine: Integer;
  end;

  /// <summary>Zeile zu einer Adresse: False, wenn die IDE keine kennt; AFileName und ALine (ab 0) sonst.</summary>
  TAtlasLineAtAddress = reference to function(AAddress: UInt64; out AFileName: string; out ALine: Integer): Boolean;

  /// <summary>Prüfung von Zielen im Text der Datei mit dem Ausführungspunkt.</summary>
  IAtlasNextStatementCheck = interface
    ['{A84C2E19-5F3D-4B70-91E6-0D7B3C5A2F81}']
    /// <summary>Ziel ATo für den Ausführungspunkt in AFrom (Zeilen ab 0).</summary>
    function Check(AFrom, ATo: Integer): TAtlasNextStatementVerdict;
    /// <summary>Innerste Routine um ALine (ab 0): Zeilen AFirst..ALast samt Kopf; False außerhalb jeder.</summary>
    function RoutineAt(ALine: Integer; out AFirst, ALast: Integer): Boolean;
  end;

  /// <summary>Folge des Setzens von AFrom auf ATo (ab 0) mit den betroffenen Zeilen AFirst..ALast.</summary>
  TAtlasNextStatementEffectOf = reference to function(AFrom, ATo: Integer;
    out AFirst, ALast: Integer): TAtlasNextStatementEffect;
  /// <summary>Kleinste Adresse der Zielzeile zwischen den Adressen um AAddress; False ohne.</summary>
  TAtlasNextStatementFindAddress = reference to function(AAddress: UInt64; const ATarget: TAtlasNextStatementTarget;
    const ALineAt: TAtlasLineAtAddress; out AFound: UInt64): Boolean;

  /// <summary>Logik von „Nächste Anweisung hier“ für das Hosting.</summary>
  TAtlasNextStatementLogic = record
    /// <summary>Prüfung für den Text der Datei mit dem Ausführungspunkt.</summary>
    NewCheck: TFunc<string, IAtlasNextStatementCheck>;
    Effect: TAtlasNextStatementEffectOf;
    FindAddress: TAtlasNextStatementFindAddress;
  end;

implementation

end.
