/// <summary>„Klasse herauslösen“: Records für Vorauswahl, Anfrage und Plan.</summary>
/// <remarks>
/// „Klasse herauslösen“ (#2151): Records für Vorauswahl, Anfrage und Plan. Eigene Unit, damit Candidates,
/// Checks und Builder ohne Zirkelbezug zu Editing.ExtractClass auskommen (#3096).</remarks>
unit Editing.ExtractClass.Types;

interface

uses
  Atlas.Common.Pascal.MemberTransfer,
  Atlas.Common.Pascal.Destructors;

type
  TExtractClassCandidate = record
    /// <summary>Id, Name, Art, Anzeige, Sichtbarkeit, wählbar und Grund wie bei „Basisklasse herauslösen“.
    /// </summary>
    Item: TTransferCandidate;
    /// <summary>Vorausgewählt.</summary>
    Checked: Boolean;
    /// <summary>Warum das Mitglied bleibt, obwohl es Gewähltes benutzt („nutzt auch FName“); '' sonst.</summary>
    Note: string;
  end;

  TExtractClassInfo = record
    ClassName: string;
    SuggestedName: string;
    SuggestedField: string;
    Candidates: TArray<TExtractClassCandidate>;
  end;

  TExtractClassRequest = record
    Name: string;
    Field: string;
    /// <summary>Ids der gewählten Mitglieder.</summary>
    Members: TArray<Integer>;
    /// <summary>Die neue Klasse bleibt in der Unit der Klasse.</summary>
    SameUnit: Boolean;
    FreeStyle: TFreeFieldsStyle;
    /// <summary>Aufrufer umschreiben statt weiterleiten; die alte Klasse bekommt die Property Accessor.</summary>
    RewriteCallers: Boolean;
    /// <summary>Name der Property auf das neue Feld; '' = AccessorName(Field) (Shared).</summary>
    Accessor: string;
    /// <summary>Mit RewriteCallers: Mitglieder, die trotzdem als Weiterleitung bleiben.</summary>
    Keep: TArray<string>;
  end;

  TExtractClassPlan = record
    ClassName: string;
    NewName: string;
    FieldName: string;
    /// <summary>Neuer Text der Unit samt neuer Klasse.</summary>
    Text: string;
    /// <summary>Kopfzeile der neuen Klasse in Text.</summary>
    NewLine: Integer;
    Moved: TArray<string>;
    /// <summary>Mitglieder, die in der alten Klasse als Weiterleitung bleiben.</summary>
    Forwarded: TArray<string>;
    /// <summary>Property der alten Klasse auf das neue Feld; '' ohne (nur mit RewriteCallers).</summary>
    Accessor: string;
    Warnings: TArray<string>;
  end;

implementation

end.
