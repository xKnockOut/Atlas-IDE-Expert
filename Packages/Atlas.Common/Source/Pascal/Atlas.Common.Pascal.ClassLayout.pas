/// <summary>Fassade für Umbauten über mehrere Klassen: liest eine Klasse samt Rümpfen und erzeugt die nötigen
/// Änderungen.</summary>
/// <remarks>
/// Gemeinsamer Baustein der Umbauten über mehrere Klassen (#664 Interface
/// herauslösen, #713 Basisklasse herauslösen, #675 Mitglied verschieben, #717
/// Zugriffsmethode durch Feld ersetzen, #716 Sicher löschen): liest eine
/// Klassendeklaration samt Rümpfen der Unit und erzeugt die Änderungen, die
/// alle diese Umbauten brauchen.
///
/// Lesen (TClassLayout.Read):
///   - Kopf: Name, Typparameter, Vorfahrenliste mit Bereich, Zeilen (samt
///     Doku-Kommentar und Attributen darüber), Einrückung, Zeile des end.
///   - Mitglieder mit Art, Sichtbarkeit (strict eingeschlossen), Direktiven,
///     Typ, Parametern, read/write einer Property, Zeilen der Deklaration samt
///     Doku-Kommentar (///) und Attributen direkt darüber und dem Rumpf in der
///     implementation. Felder einer Gruppe („FA, FB: Integer“) sind je ein
///     Mitglied mit derselben Deklaration. Überladene Methoden finden ihren
///     Rumpf über die Parametertypen.
///   - Abschnitte (private … published) mit ihren Mitgliedern.
///   - Verwendung: welche Mitglieder ein Mitglied in Deklaration und Rumpf
///     benutzt (Bezeichner ohne Punkt davor oder mit Self.), und welche
///     Mitglieder es benutzen.
///
/// Ändern (TClassEdits): Mitglied samt Rumpf löschen (eine Feldgruppe behält
/// die übrigen Namen), Deklarationen in einen Abschnitt einfügen (Felder vor
/// die Methoden des Abschnitts, sonst ans Ende; ohne passenden Abschnitt ein
/// neuer vor end), Vorfahrenliste ersetzen, Rumpf mit anderem Klassennamen
/// kopieren und Rümpfe hinter die letzte Methode einer Klasse setzen.
///
/// Teile: Lesen in Atlas.Common.Pascal.ClassLayout.Reader, Ändern (TClassEdits) in
/// Atlas.Common.Pascal.ClassLayout.Edits, Typen und Auswertung in Atlas.Common.Pascal.ClassLayout.Shared.</remarks>
unit Atlas.Common.Pascal.ClassLayout;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.ClassLayout.Shared;

type
  // Weiterleitungen, damit Aufrufer die Typen weiter aus der Fassade beziehen.
  TClassVisibility = Atlas.Common.Pascal.ClassLayout.Shared.TClassVisibility;
  TClassMemberKind = Atlas.Common.Pascal.ClassLayout.Shared.TClassMemberKind;
  TClassMember = Atlas.Common.Pascal.ClassLayout.Shared.TClassMember;
  TClassSource = Atlas.Common.Pascal.ClassLayout.Shared.TClassSource;
  TClassSection = Atlas.Common.Pascal.ClassLayout.Shared.TClassSection;

  /// <summary>Gelesene Klasse samt Read; alles Übrige erbt sie von TClassLayoutData.</summary>
  TClassLayout = class(TClassLayoutData)
  public
    /// <summary>Liest ADecl (TypeDecl mit ClassType); der Aufrufer gibt das Objekt frei. ATree und AText müssen
    /// so lange leben wie das Objekt.</summary>
    class function Read(ATree: TSyntaxTree; const AText: string; ADecl: TSyntaxNode): TClassLayout; static;
  end;

/// <summary>Bezeichner nach Delphi-Regeln (Buchstabe oder _, danach auch Ziffern, optional &amp; davor).
/// </summary>
function IsIdentifier(const AName: string): Boolean;
/// <summary>Index des ersten Tokens ab AOffset; Length(ATokens) dahinter.</summary>
function TokenIndexAt(const ATokens: TArray<TPascalToken>; AOffset: Integer): Integer;

implementation

uses
  Atlas.Text.Lines,
  Atlas.Common.Pascal.ClassLayout.Reader;

function IsIdentifier(const AName: string): Boolean;
begin
  Result := Atlas.Common.Pascal.ClassLayout.Shared.IsIdentifier(AName);
end;

function TokenIndexAt(const ATokens: TArray<TPascalToken>; AOffset: Integer): Integer;
begin
  Result := Atlas.Common.Pascal.ClassLayout.Shared.TokenIndexAt(ATokens, AOffset);
end;

{ TClassLayout }

class function TClassLayout.Read(ATree: TSyntaxTree; const AText: string; ADecl: TSyntaxNode): TClassLayout;
begin
  Result := TClassLayout.Create;
  try
    Result.FTree := ATree;
    Result.FText := AText;
    Result.FLines := TTextLines.SplitLines(AText, Result.LineBreak);
    Result.Decl := ADecl;
    Result.ClassNode := ADecl.FindChild(TSyntaxKind.ClassType);
    Result.Name := ADecl.Name;
    TClassLayoutReader.Run(Result);
  except
    Result.Free;
    raise;
  end;
end;

end.
