/// <summary>Suche nach Bedeutung in der Befehlspalette, eingeleitet mit „?“.</summary>
/// <remarks>
/// Suche nach Bedeutung in der Befehlspalette (#2294), ohne VCL und Open Tools API: Beginnt die Eingabe mit „?“,
/// zeigt die Palette die Gruppe „Suche nach Bedeutung“ mit der Frage als einzigem Eintrag; Enter stellt die Frage
/// (AAsk), die Stellen erscheinen im Ergebnisfenster. Beim Tippen fragt sie den Server nicht: Die erste Frage liest
/// alle Projekt-Units. Ohne Frage („?“ allein) steht ein Beispiel in der Statuszeile.</remarks>
unit Atlas.IDE.Search.Meaning.Adapters.Palette;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract;

type
  /// <summary>Texte der Gruppe in der Sprache von Base.</summary>
  TAtlasMeaningPaletteTexts = record
    /// <summary>„Suche nach Bedeutung“.</summary>
    Title: string;
    /// <summary>Statuszeile mit Frage: „Enter: Stellen im Ergebnisfenster · ohne KI“.</summary>
    Status: string;
    /// <summary>Statuszeile ohne Frage: Beispiel.</summary>
    Empty: string;
    /// <summary>Pfad des Eintrags, gedimmt („Suche“).</summary>
    Path: string;
  end;

  TAtlasMeaningPaletteSource = class(TInterfacedObject, IAtlasPaletteSource, IAtlasPalettePrefix)
  public const
    cPrefix = '?';
    cItemId = 'Atlas.Search.Meaning';
  private
    FTexts: TAtlasMeaningPaletteTexts;
    FAsk: TProc<string>;
    FShow: TProc<TAtlasPaletteGroup>;
    FQuestion: string;
  public
    /// <summary>Quelle mit den Texten ATexts; AAsk stellt die Frage.</summary>
    constructor Create(const ATexts: TAtlasMeaningPaletteTexts; const AAsk: TProc<string>);
    /// <summary>Frage hinter „?“, ohne Leerzeichen am Rand; False ohne Präfix.</summary>
    class function QuestionOf(const APattern: string; out AQuestion: string): Boolean; static;
    /// <inheritdoc/>
    function Prefix: string;
    /// <inheritdoc/>
    procedure Opened(const AShow: TProc<TAtlasPaletteGroup>);
    /// <inheritdoc/>
    procedure Changed(const APattern: string);
    /// <inheritdoc/>
    procedure Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
    /// <inheritdoc/>
    procedure Closed;
  end;

implementation

{ TAtlasMeaningPaletteSource }

constructor TAtlasMeaningPaletteSource.Create(const ATexts: TAtlasMeaningPaletteTexts; const AAsk: TProc<string>);
begin
  inherited Create;
  FTexts := ATexts;
  FAsk := AAsk;
end;

class function TAtlasMeaningPaletteSource.QuestionOf(const APattern: string; out AQuestion: string): Boolean;
begin
  AQuestion := '';
  Result := APattern.StartsWith(cPrefix);
  if Result then
  begin
    AQuestion := Trim(Copy(APattern, Length(cPrefix) + 1, MaxInt));
  end;
end;

function TAtlasMeaningPaletteSource.Prefix: string;
begin
  Result := cPrefix;
end;

procedure TAtlasMeaningPaletteSource.Opened(const AShow: TProc<TAtlasPaletteGroup>);
begin
  FShow := AShow;
end;

procedure TAtlasMeaningPaletteSource.Changed(const APattern: string);
var
  mItem: TAtlasCommand;
begin
  if not QuestionOf(APattern, FQuestion) then
  begin
    FQuestion := '';
  end;
  if not Assigned(FShow) then
  begin
    Exit;
  end;
  if FQuestion = '' then
  begin
    FShow(TAtlasPaletteGroup.Create(FTexts.Title, FTexts.Empty, '', nil));
    Exit;
  end;
  mItem := Default(TAtlasCommand);
  mItem.Id := cItemId;
  mItem.Caption := FQuestion;
  mItem.Path := FTexts.Path;
  mItem.IsAtlas := True;
  FShow(TAtlasPaletteGroup.Create(FTexts.Title, FTexts.Status, '', TArray<TAtlasCommand>.Create(mItem)));
end;

procedure TAtlasMeaningPaletteSource.Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
begin
  if (AItem.Id = cItemId) and (AAction <> TAtlasPaletteAction.Copy) and (FQuestion <> '') and Assigned(FAsk) then
  begin
    FAsk(FQuestion);
  end;
end;

procedure TAtlasMeaningPaletteSource.Closed;
begin
  FShow := nil;
end;

end.
