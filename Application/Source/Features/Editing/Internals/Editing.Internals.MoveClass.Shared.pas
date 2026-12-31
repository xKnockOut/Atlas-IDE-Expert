/// <summary>Gemeinsame Typen für „Klasse in eigene Unit verschieben“: Ursprungs-Unit und Namen eines
/// Verschiebens.</summary>
/// <remarks>
/// Gemeinsame Typen für „Klasse in eigene Unit verschieben“ (#103 Teil B, #3901): Ursprungs-Unit und Namen eines
/// Verschiebens. Fassade und Teil-Units binden diese Unit ein, sie selbst keine von ihnen.</remarks>
unit Editing.Internals.MoveClass.Shared;

interface

uses
  Atlas.Common.Pascal.SyntaxTree;

type
  /// <summary>Ursprungs-Unit, aus der die Klasse wandert.</summary>
  TMoveClassSource = record
    FileName: string;
    Text: string;
    Tree: TSyntaxTree;
    /// <summary>Typkommentar über den Rümpfen ({ TKunde }) mitnehmen (#1838); Create setzt True.</summary>
    TypeComments: Boolean;
    /// <summary>Ursprungs-Unit AFileName mit Text und Syntaxbaum ATree (gehört dem Aufrufer); Typkommentare sind
    /// an.</summary>
    class function Create(const AFileName, AText: string; ATree: TSyntaxTree): TMoveClassSource; static;
  end;

  /// <summary>Namen eines Verschiebens: Ursprungs-Unit, neue Unit, Klasse.</summary>
  TMoveClassNames = record
    OriginUnit: string;
    NewUnit: string;
    ClassName: string;
    /// <summary>Namen eines Verschiebens: Ursprungs-Unit, neue Unit und Klasse.</summary>
    class function Create(const AOriginUnit, ANewUnit, AClassName: string): TMoveClassNames; static;
  end;

implementation

{ TMoveClassSource }

class function TMoveClassSource.Create(const AFileName, AText: string; ATree: TSyntaxTree): TMoveClassSource;
begin
  Result.FileName := AFileName;
  Result.Text := AText;
  Result.Tree := ATree;
  Result.TypeComments := True;
end;

{ TMoveClassNames }

class function TMoveClassNames.Create(const AOriginUnit, ANewUnit, AClassName: string): TMoveClassNames;
begin
  Result.OriginUnit := AOriginUnit;
  Result.NewUnit := ANewUnit;
  Result.ClassName := AClassName;
end;

end.
