/// <summary>Werttypen der Klammer- und Blockpaare als Contract, damit Contracts anderer Features sie führen
/// dürfen.</summary>
/// <remarks>
/// Werttypen der Klammer- und Blockpaare (#514) als Contract, damit Contracts anderer Features sie führen dürfen
/// (#3093): Atlas.Plugin.Editor.Pairs (Analyse) führt die Typen als Alias weiter.
/// </remarks>
unit Atlas.Plugin.Editor.Contract.Pairs;

interface

type
  TAtlasPairToken = record
    /// <summary>0-basierte Zeile und Zeichenindex in der Zeile.</summary>
    Line: Integer;
    Character: Integer;
    Length: Integer;
    Depth: Integer;
    Unpaired: Boolean;
    IsWord: Boolean;
    /// <summary>Schlüsselwort der Anweisung, zu der der Block gehört (if, then, for, procedure …, #653).</summary>
    Owner: Boolean;
    /// <summary>Verschachtelung der Routine, in der das Token steht; 0 = Routine auf oberster Ebene (#1788).</summary>
    Routine: Integer;
  end;

  /// <summary>Gepaarter Block (begin … end, repeat … until, class … end …), 0-basiert.</summary>
  TAtlasPairBlock = record
    OpenLine: Integer;
    OpenCharacter: Integer;
    CloseLine: Integer;
    CloseCharacter: Integer;
    Depth: Integer;
    /// <summary>Erstes Besitzer-Schlüsselwort vor dem Öffner (if, else, for, procedure …), sonst der Öffner
    /// (#653).</summary>
    OwnerLine: Integer;
    OwnerCharacter: Integer;
    /// <summary>Verschachtelung der Routine, in der der Block steht; 0 = oberste Ebene (#1788).</summary>
    Routine: Integer;
    /// <summary>Rumpf einer Routine (begin bzw. asm nach dem Kopf, #1788).</summary>
    IsRoutine: Boolean;
  end;

  /// <summary>Gefärbter Teil eines abgeleiteten Texts, z. B. des mitlaufenden Kopfs (#1229); Start 1-basiert.
  /// </summary>
  TAtlasPairSpan = record
    Start: Integer;
    Length: Integer;
    Depth: Integer;
    Unpaired: Boolean;
    /// <summary>Verschachtelung der Routine (#1788).</summary>
    Routine: Integer;
  end;

implementation

end.
