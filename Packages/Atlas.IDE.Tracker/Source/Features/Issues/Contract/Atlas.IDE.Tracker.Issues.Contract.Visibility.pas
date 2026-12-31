/// <summary>Vertrag für die Sichtbarkeit von Kommentaren im Issue-Tracker (#2436): wer einen Kommentar sieht und für
/// wen ein neuer geschrieben wird.</summary>
/// <remarks>
/// YouTrack kann einen Kommentar auf Gruppen und Benutzer beschränken; GitHub kennt das nicht, dort sieht ihn jeder,
/// der das Issue sieht.
/// - Gelesen: TAtlasCommentVisibility an jedem Kommentar.
/// - Geschrieben: TAtlasCommentAudience, für alle, für eine Gruppe oder wie im Projekt vorgegeben. Ist von der Gruppe
///   nur der Name bekannt (aus der Einstellung), sucht der Anbieter sie; findet er sie nicht, geht der Kommentar nicht
///   hinaus: lieber gar nicht als versehentlich für alle.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Visibility;

interface

type
  /// <summary>Gruppe des Trackers.</summary>
  TAtlasCommentGroup = record
    /// <summary>Kennung zum Schreiben ("3-2"); '' = nur der Name ist bekannt.</summary>
    Id: string;
    /// <summary>Name ("Nur Entwicklung").</summary>
    Name: string;
    /// <summary>Gruppe AName mit der Kennung AId, ohne Leerraum am Rand.</summary>
    class function Create(const AId, AName: string): TAtlasCommentGroup; static;
    /// <summary>Weder Kennung noch Name.</summary>
    function IsEmpty: Boolean;
    /// <summary>Dieselbe Gruppe: gleiche Kennung, ohne Kennung gleicher Name (ohne Groß-/Kleinschreibung).</summary>
    function SameAs(const AOther: TAtlasCommentGroup): Boolean;
  end;

  /// <summary>Wer einen vorhandenen Kommentar sieht.</summary>
  TAtlasCommentVisibility = record
    /// <summary>Beschränkt; sonst sieht ihn jeder, der das Issue sieht.</summary>
    Limited: Boolean;
    /// <summary>Gruppen, die ihn sehen.</summary>
    Groups: TArray<TAtlasCommentGroup>;
    /// <summary>Anzeigenamen der Benutzer, die ihn sehen.</summary>
    Users: TArray<string>;
    /// <summary>„Nur Entwicklung, Anna Berger“: Gruppen vor Benutzern; '' = für alle oder ohne Namen.</summary>
    function Names: string;
  end;

  /// <summary>Für wen ein neuer Kommentar geschrieben wird. Ein frischer Record heißt „wie im Projekt vorgegeben“: Wer
  /// die Sichtbarkeit nicht kennt, schreibt so nie weiter als eingestellt.</summary>
  TAtlasCommentAudience = record
    /// <summary>Ausdrücklich gewählt; sonst gilt die Vorgabe des Projekts.</summary>
    Chosen: Boolean;
    /// <summary>Gruppe, die ihn sehen soll; leer = für alle. Ohne Chosen ohne Bedeutung.</summary>
    Group: TAtlasCommentGroup;
    /// <summary>Wie im Projekt vorgegeben.</summary>
    class function ProjectDefault: TAtlasCommentAudience; static;
    /// <summary>Ausdrücklich für alle.</summary>
    class function Everyone: TAtlasCommentAudience; static;
    /// <summary>Nur für AGroup; eine leere Gruppe heißt für alle.</summary>
    class function Only(const AGroup: TAtlasCommentGroup): TAtlasCommentAudience; static;
    /// <summary>Ausdrücklich auf eine Gruppe beschränkt?</summary>
    function Limited: Boolean;
    /// <summary>Die Wahl; ohne sie die Gruppe ADefault des Projekts ('' = für alle).</summary>
    function OrDefault(const ADefault: string): TAtlasCommentAudience;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasCommentGroup }

class function TAtlasCommentGroup.Create(const AId, AName: string): TAtlasCommentGroup;
begin
  Result.Id := Trim(AId);
  Result.Name := Trim(AName);
end;

function TAtlasCommentGroup.IsEmpty: Boolean;
begin
  Result := (Id = '') and (Name = '');
end;

function TAtlasCommentGroup.SameAs(const AOther: TAtlasCommentGroup): Boolean;
begin
  if (Id <> '') and (AOther.Id <> '') then
  begin
    Exit(Id = AOther.Id);
  end;
  Result := SameText(Name, AOther.Name);
end;

{ TAtlasCommentVisibility }

function TAtlasCommentVisibility.Names: string;
var
  mNames: TArray<string>;
  mGroup: TAtlasCommentGroup;
begin
  mNames := nil;
  for mGroup in Groups do
  begin
    if mGroup.Name <> '' then
    begin
      mNames := mNames + [mGroup.Name];
    end;
  end;
  Result := string.Join(', ', mNames + Users);
end;

{ TAtlasCommentAudience }

class function TAtlasCommentAudience.ProjectDefault: TAtlasCommentAudience;
begin
  Result := Default(TAtlasCommentAudience);
end;

class function TAtlasCommentAudience.Everyone: TAtlasCommentAudience;
begin
  Result := Only(Default(TAtlasCommentGroup));
end;

class function TAtlasCommentAudience.Only(const AGroup: TAtlasCommentGroup): TAtlasCommentAudience;
begin
  Result.Chosen := True;
  Result.Group := AGroup;
end;

function TAtlasCommentAudience.Limited: Boolean;
begin
  Result := Chosen and not Group.IsEmpty;
end;

function TAtlasCommentAudience.OrDefault(const ADefault: string): TAtlasCommentAudience;
begin
  if Chosen then
  begin
    Exit(Self);
  end;
  Result := Only(TAtlasCommentGroup.Create('', ADefault));
end;

end.
