/// <summary>Gemeinsame Typen von Editing.Internals.MethodOrder und seinen Teilen.</summary>
/// <remarks>
/// Gemeinsame Typen von Editing.Internals.MethodOrder und seinen Teilen (Blocks, Headers, Arrangement, Placement, Review).
/// Die Fassade Editing.Internals.MethodOrder gibt sie unter denselben Namen weiter; die Teile binden nur diese Unit ein, damit
/// zwischen Fassade und Teilen kein uses-Zyklus entsteht.</remarks>
unit Editing.Internals.MethodOrder.Types;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.TypeComments;

type
  {$SCOPEDENUMS ON}
  /// <summary>Ordnung der Rümpfe; Off schaltet Verschieben und Befehl ab (editor.methodPlacement).</summary>
  TMethodPlacement = (Off, Declaration, Alphabetical, Grouped);

  /// <summary>Warum ein Rumpf stehen bleibt.</summary>
  TMethodStayReason = (None, Region, Conditional, SharedLine);
  {$SCOPEDENUMS OFF}

  TMethodMove = record
    TypeName: string;
    Name: string;
    /// <summary>Zeile des Kopfs im Text vor der Änderung.</summary>
    Line: Integer;
    /// <summary>Zeile des Kopfs danach; bei stehen bleibenden Rümpfen -1.</summary>
    NewLine: Integer;
    /// <summary>Zeilen vom Kopf bis zum abschließenden end.</summary>
    Size: Integer;
    /// <summary>Verschiebung in Rümpfen; negativ = nach oben.</summary>
    Delta: Integer;
    /// <summary>Bleibt stehen (Grund in Reason).</summary>
    Fixed: Boolean;
    Reason: TMethodStayReason;
  end;

  /// <summary>Was das Ordnen außer der Ordnung braucht (#1834).</summary>
  TMethodOrderOptions = record
    Placement: TMethodPlacement;
    /// <summary>Lebenszyklus auch bei Declaration und Alphabetical zuerst.</summary>
    LifecycleFirst: Boolean;
    /// <summary>Form des Kommentars, den PlaceNew für Typen mit nur neuen Rümpfen anlegt; Off = keinen.</summary>
    TypeComment: TTypeCommentStyle;
    /// <summary>Breite der Trennlinie; 0 = Vorgabe.</summary>
    LineLength: Integer;
    /// <summary>Leerzeilen an den Grenzen verschobener Rümpfe angleichen (#1839).</summary>
    BlankLines: Boolean;
    /// <summary>Nur APlacement, ohne Vorziehen, ohne neuen Kommentar und ohne Angleichen der Leerzeilen.</summary>
    class function Create(APlacement: TMethodPlacement): TMethodOrderOptions; static;
  end;

  TMethodOrderResult = record
    Edits: TArray<TTextEdit>;
    /// <summary>Verschobene Rümpfe in der neuen Reihenfolge, danach die stehen bleibenden.</summary>
    Moves: TArray<TMethodMove>;
  end;

  /// <summary>Stand eines Typs für die Regel method-order (#1840).</summary>
  TMethodTypeReview = record
    TypeName: string;
    /// <summary>Typname im Kopf des ersten Rumpfs (nach Zeilen).</summary>
    NameRange: TTextRange;
    /// <summary>Ordnet nur die Rümpfe dieses Typs untereinander; nil = sie stehen schon in der Ordnung.</summary>
    OrderEdits: TArray<TTextEdit>;
    /// <summary>Fügt den fehlenden Typkommentar ein; nil = vorhanden oder TypeComment Off.</summary>
    CommentEdits: TArray<TTextEdit>;
    /// <summary>Zeile des einzufügenden Kommentars mit dem Typnamen, z. B. "{ TKunde }"; '' ohne.</summary>
    CommentText: string;
  end;

implementation

{ TMethodOrderOptions }

class function TMethodOrderOptions.Create(APlacement: TMethodPlacement): TMethodOrderOptions;
begin
  Result.Placement := APlacement;
  Result.LifecycleFirst := False;
  Result.TypeComment := TTypeCommentStyle.Off;
  Result.LineLength := 0;
  Result.BlankLines := False;
end;

end.
