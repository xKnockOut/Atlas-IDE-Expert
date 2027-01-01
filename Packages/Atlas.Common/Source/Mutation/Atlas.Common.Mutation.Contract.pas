/// <summary>Contract des Framework-Features Mutation (#1460): Mutanten und Operatoren, an denen sich zeigt, ob Tests
/// eine Stelle absichern.</summary>
/// <remarks>
/// Contract des Framework-Features Mutation (#1460): kleine, gezielte Fehler
/// (Mutanten) im Quelltext, an denen sich zeigt, ob die DUnitX-Tests eine
/// Stelle wirklich absichern. Bleiben alle Tests grün, „überlebt“ der Mutant.
/// Atlas.Common.Mutation.Generator erzeugt die Mutanten aus dem Syntaxbaum,
/// Atlas.Common.Mutation.Report gibt sie als Liste, JSON oder Patch aus. Bauen
/// und Testen ist Sache des Plugins (bzw. einer CI); hier wird nichts
/// ausgeführt.
///
/// Operatoren der ersten Ausbaustufe (Kennung für Einstellungen und JSON):
///   boundary    &lt;  &lt;-&gt; &lt;=,  &gt;  &lt;-&gt; &gt;=
///   equality    =  &lt;-&gt; &lt;&gt;
///   logical     and &lt;-&gt; or
///   not         not entfernen
///   arithmetic  +  &lt;-&gt; -
///   increment   + 1 bzw. - 1 entfernen
///   boolean     True &lt;-&gt; False
///   number      0 &lt;-&gt; 1
///   statement   Prozeduraufruf oder Zuweisung entfernen
///   exit        Exit(x) durch Exit(Default(Ergebnistyp))</remarks>
unit Atlas.Common.Mutation.Contract;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Documents.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Art der Veränderung (siehe Kopf der Unit).</summary>
  TMutationOperator = (Boundary, Equality, Logical, RemoveNot, Arithmetic, RemoveIncrement, BooleanLiteral,
    NumberLiteral, RemoveStatement, ExitDefault);
{$SCOPEDENUMS OFF}
  TMutationOperators = set of TMutationOperator;

  /// <summary>Ein Mutant: Der Text zwischen StartOffset und EndOffset wird durch Replacement ersetzt.</summary>
  TMutant = record
    /// <summary>Laufende Nummer in der Datei ab 1, in der Reihenfolge des Quelltexts.</summary>
    Id: Integer;
    /// <summary>Art der Änderung (etwa Vergleich oder Operator getauscht), siehe TMutationOperator.</summary>
    Operator: TMutationOperator;
    /// <summary>Routine mit Rumpf, in der die Stelle steht ("TFoo.Bar"); lokale Routinen mit dem Namen der
    /// äußeren davor ("TFoo.Bar.Lokal").</summary>
    Routine: string;
    /// <summary>Ersetzter Bereich (Zeilen und Spalten ab 0).</summary>
    Range: TTextRange;
    /// <summary>Offsets ab 0 im Text; EndOffset hinter dem letzten Zeichen.</summary>
    StartOffset: Integer;
    EndOffset: Integer;
    /// <summary>Bisheriger Text des Bereichs.</summary>
    Original: string;
    /// <summary>Neuer Text; '' = entfernt.</summary>
    Replacement: string;
  end;

  /// <summary>Auswahl für den Generator.</summary>
  TMutationOptions = record
    Operators: TMutationOperators;
    /// <summary>Nur diese Routine: voller Name ("TFoo.Bar") oder letzter Teil ("Bar"), Groß-/Kleinschreibung
    /// egal; '' = alle Routinen.</summary>
    Routine: string;
    /// <summary>Nur Stellen, die in diesen Zeilen (ab 0) beginnen; -1 = keine Grenze.</summary>
    FirstLine: Integer;
    LastLine: Integer;
    /// <summary>Symbole für die aktiven Zweige der bedingten Kompilierung (leer = Vordefinitionen für Win32 und
    /// Delphi 13); Code in inaktiven Zweigen wird nie mutiert.</summary>
    Defines: TArray<string>;
    /// <summary>Antwort auf Declared(X) in Direktiven; nil = unbekannt.</summary>
    Declared: TDeclaredFunc;
    /// <summary>Alle Operatoren, alle Routinen, ohne Zeilengrenze und ohne Symbole.</summary>
    class function Default: TMutationOptions; static;
  end;

implementation

uses
  System.SysUtils;

{ TMutationOptions }

class function TMutationOptions.Default: TMutationOptions;
begin
  Result.Operators := [Low(TMutationOperator)..High(TMutationOperator)];
  Result.Routine := '';
  Result.FirstLine := -1;
  Result.LastLine := -1;
  Result.Defines := nil;
end;

end.
