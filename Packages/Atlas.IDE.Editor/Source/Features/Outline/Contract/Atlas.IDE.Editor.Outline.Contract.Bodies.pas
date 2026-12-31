/// <summary>Vertrag der fehlenden Rümpfe in der Gliederung: Anfrage an den Server und Stelle im neuen Rumpf.</summary>
/// <remarks>
/// Das Fenster fragt nach der Anfrage für ein Mitglied oder einen Typ und reicht sie an den Aufrufer weiter, der die
/// Code-Aktion holt (#2577).</remarks>
unit Atlas.IDE.Editor.Outline.Contract.Bodies;

interface

uses
  Atlas.Plugin.Outline.Contract;

type
  /// <summary>Anfrage für die Code-Aktion: Knoten, deren Rumpf entsteht, und der Bereich (0-basiert).</summary>
  TAtlasOutlineBodyRequest = record
    Nodes: TArray<Integer>;
    StartLine: Integer;
    StartCharacter: Integer;
    EndLine: Integer;
    EndCharacter: Integer;
    /// <summary>Typ, dem die Rümpfe gehören; -1 ohne.</summary>
    TypeNode: Integer;
    /// <summary>Ohne Einträge, also nichts anzulegen?</summary>
    function IsEmpty: Boolean;
  end;

  /// <summary>Welche Rümpfe fehlen, welcher Bereich sie beim Server auslöst und wo der Cursor danach steht.
  /// </summary>
  IAtlasOutlineBodyPlan = interface
    ['{7D0E5B1C-6B0F-4E53-9A3C-2F7B1D94C6A1}']
    /// <summary>Nur der Rumpf von ANode; leer, wenn ihm keiner fehlt.</summary>
    function ForMember(const ANodes: TAtlasOutlineNodes; ANode: Integer): TAtlasOutlineBodyRequest;
    /// <summary>Alle fehlenden Rümpfe des Typs von ANode; leer, wenn keiner fehlt.</summary>
    function ForType(const ANodes: TAtlasOutlineNodes; ANode: Integer): TAtlasOutlineBodyRequest;
    /// <summary>Stelle im ersten neuen Rumpf: Zeile nach dem ersten „begin“ in ANewText, eingefügt ab Zeile
    /// AStartLine (0-basiert); Zeichen: Einzug dieser Zeile, leer der von „begin“ plus zwei. False ohne begin.
    /// </summary>
    function BodyCursor(AStartLine: Integer; const ANewText: string; out ALine, ACharacter: Integer): Boolean;
    /// <summary>Stelle im Rumpf von AQualified (TTyp.Name) in ALines: Zeile nach dem „begin“, das dem Kopf folgt;
    /// mit AFromLine ab dieser Zeile gesucht. False ohne Treffer.</summary>
    function FindBody(const ALines: TArray<string>; const AQualified: string; AFromLine: Integer;
      out ALine, ACharacter: Integer): Boolean;
  end;

implementation

{ TAtlasOutlineBodyRequest }

function TAtlasOutlineBodyRequest.IsEmpty: Boolean;
begin
  Result := Nodes = nil;
end;

end.
