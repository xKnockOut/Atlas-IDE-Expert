/// <summary>Vertrag der Mehrfachauswahl in der Gliederung: Mitglieder einer Klasse und ihre Umbauten.</summary>
/// <remarks>
/// Das Fenster hält über IAtlasOutlineMemberPlan seine Auswahl in einer Klasse; der Aufrufer erkennt damit die
/// Umbauten unter den Code-Aktionen des Servers (#2578).</remarks>
unit Atlas.IDE.Editor.Outline.Contract.Members;

interface

uses
  Atlas.Plugin.Outline.Contract;

type
  {$SCOPEDENUMS ON}
  /// <summary>Umbauten im Kontextmenü, in der Reihenfolge des Menüs.</summary>
  TAtlasOutlineRefactoring = (MoveUp, MoveDown, ExtractInterface, ExtractSuperclass, SafeDelete);
  {$SCOPEDENUMS OFF}

  /// <summary>Gewähltes Mitglied: Knoten, Name und Anfang des Namens (0-basiert).</summary>
  TAtlasOutlineMember = record
    Node: Integer;
    Name: string;
    Line: Integer;
    Character: Integer;
  end;

  /// <summary>Gewählte Mitglieder in der Reihenfolge der Liste.</summary>
  TAtlasOutlineMembers = TArray<TAtlasOutlineMember>;

  /// <summary>Umbau, den der Server für die Auswahl anbietet: Client-Befehl und seine Argumente.</summary>
  TAtlasOutlineRefactorAction = record
    Refactoring: TAtlasOutlineRefactoring;
    Command: string;
    ArgumentsJson: string;
  end;

  /// <summary>Angebotene Umbauten.</summary>
  TAtlasOutlineRefactorActions = TArray<TAtlasOutlineRefactorAction>;

  /// <summary>Auswahl der Gliederung für die Umbauten.</summary>
  IAtlasOutlineMemberPlan = interface
    ['{B4C1F9E2-0D57-4B0A-8E6F-51A7C3D20B84}']
    /// <summary>Typ des Mitglieds ANode (Feld, Methode oder Property einer Klasse); -1 sonst.</summary>
    function OwnerOf(const ANodes: TAtlasOutlineNodes; ANode: Integer): Integer;
    /// <summary>Gewählte Knoten ASelected, beschränkt auf Mitglieder der Klasse des Ankers AAnchor (zuletzt
    /// geklickt); ist der Anker kein Mitglied, nur er selbst (oder nichts bei -1).</summary>
    function Restrict(const ANodes: TAtlasOutlineNodes; AAnchor: Integer;
      const ASelected: TArray<Integer>): TArray<Integer>;
    /// <summary>Steht ANode in ANodes?</summary>
    function Contains(const ANodes: TArray<Integer>; ANode: Integer): Boolean;
    /// <summary>Mitglieder zu den Knoten ASelected; Knoten, die keine Mitglieder sind, fallen weg.</summary>
    function Members(const ANodes: TAtlasOutlineNodes; const ASelected: TArray<Integer>): TAtlasOutlineMembers;
    /// <summary>Namen der Mitglieder (für die Vorauswahl der Dialoge).</summary>
    function Names(const AMembers: TAtlasOutlineMembers): TArray<string>;
    /// <summary>Umbau zum Client-Befehl ACommand mit den Argumenten AArgumentsJson; False bei anderen Befehlen.
    /// </summary>
    function ActionOf(const ACommand, AArgumentsJson: string; out AAction: TAtlasOutlineRefactorAction): Boolean;
    /// <summary>AActions in der Reihenfolge des Menüs, je Umbau einmal.</summary>
    function Ordered(const AActions: TAtlasOutlineRefactorActions): TAtlasOutlineRefactorActions;
    /// <summary>Argumente von atlas.safeDelete ([uri, position]) mit allen Mitgliedern statt der Position;
    /// unverändert, wenn sie kein Array mit URI sind.</summary>
    function SafeDeleteArguments(const AArgumentsJson: string; const AMembers: TAtlasOutlineMembers): string;
  end;

implementation

end.
