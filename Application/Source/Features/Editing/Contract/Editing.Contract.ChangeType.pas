/// <summary>Vertrag von „Typ ändern“ (#2153): Datenfluss und Prüfung, die der Host beisteuert.</summary>
/// <remarks>Das Feature kennt weder den Datenfluss des Sprachservers noch die Prüfregeln: Der Host übersetzt beide in
/// diese Typen.</remarks>
unit Editing.Contract.ChangeType;

interface

uses
  Atlas.Common.Documents.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Art einer Kante: Symbol des Projekts, Symbol außerhalb, unsichere Kante, Wert verlässt das
  /// Projekt.</summary>
  TChangeTypeLinkKind = (Symbol, Outside, Unsafe, Leaves);
  {$SCOPEDENUMS OFF}

  /// <summary>Stelle im Quelltext samt ihrer Zeile.</summary>
  TChangeTypePlace = record
    FileName: string;
    Position: TTextPosition;
    /// <summary>Zeile ohne Einrückung.</summary>
    LineText: string;
    /// <summary>Stelle APosition in AFileName mit dem Text ALineText ihrer Zeile.</summary>
    class function Create(const AFileName: string; const APosition: TTextPosition;
      const ALineText: string): TChangeTypePlace; static;
  end;

  /// <summary>Eine Kante des Datenflusses: das verbundene Symbol (Deklaration) und die Stelle, an der der Wert
  /// übergeht.</summary>
  TChangeTypeLink = record
    Kind: TChangeTypeLinkKind;
    Name: string;
    FileName: string;
    /// <summary>Name der Deklaration.</summary>
    Position: TTextPosition;
    /// <summary>Aufgerufener, Typumwandlung oder Property, über die der Wert geht; '' ohne.</summary>
    Via: string;
    /// <summary>Grund einer unsicheren Kante.</summary>
    Reason: string;
    Place: TChangeTypePlace;
  end;

  /// <summary>Kanten des Symbols, dessen Deklarationsname an APosition steht, in beide Richtungen.</summary>
  TChangeTypeFlow = reference to function(const AFileName: string;
    const APosition: TTextPosition): TArray<TChangeTypeLink>;

  /// <summary>Befund einer Prüfregel nach der Änderung.</summary>
  TChangeTypeFinding = record
    /// <summary>Zeile ab 0.</summary>
    Line: Integer;
    Rule: string;
    Message: string;
  end;

  /// <summary>Befunde, die AFileName mit ANewText hat und mit AOldText nicht hatte.</summary>
  TChangeTypeCheck = reference to function(const AFileName, AOldText, ANewText: string): TArray<TChangeTypeFinding>;

  /// <summary>Prüfung nach „Typ ändern“; setzt der Host um.</summary>
  IChangeTypeCheck = interface
    ['{1F6B83D2-07EC-4C59-A9D4-E25C7084B31A}']
    /// <summary>Befunde, die AFileName mit ANewText hat und mit AOldText nicht hatte.</summary>
    function NewFindings(const AFileName, AOldText, ANewText: string): TArray<TChangeTypeFinding>;
  end;

implementation

{ TChangeTypePlace }

class function TChangeTypePlace.Create(const AFileName: string; const APosition: TTextPosition;
  const ALineText: string): TChangeTypePlace;
begin
  Result.FileName := AFileName;
  Result.Position := APosition;
  Result.LineText := ALineText;
end;

end.
