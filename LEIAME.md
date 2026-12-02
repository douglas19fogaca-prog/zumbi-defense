# Zumbi Defense (v0.3)

Tower defense de apocalipse zumbi para Android, feito em **Godot 4.3** (GDScript).

## Como jogar
- Toque num ponto **+** ao lado da estrada e escolha uma torre no menu que aparece.
- Toque numa torre para melhorar (até nível 3) ou vender (devolve 60%).
- Aperte **Iniciar onda** quando estiver pronto. São 10 ondas; se 20 vidas acabarem, o abrigo cai.
- O botão **1x/2x** acelera o jogo.

| Torre | Custo | Ponto forte |
|---|---|---|
| Atirador | $60 | Dano alto, alcance longo, tiro lento |
| Metralhadora | $80 | Tiro muito rápido, dano baixo |
| Lança-chamas | $110 | Queima vários zumbis num cone, alcance curto |

| Zumbi | Característica |
|---|---|
| Comum | Lento, vida média |
| Corredor | Rápido e frágil |
| Tanque | Muito lento, muita vida, tira 4 vidas se chegar |

## Abrir no computador
1. Baixe o Godot 4.3 (versão padrão, não a .NET): https://godotengine.org/download
2. No Godot, clique em **Importar** e escolha o arquivo `project.godot` desta pasta.
3. Aperte **F5** para jogar no PC (o mouse faz o papel do dedo).

## Gerar o APK para Android
1. No Godot: **Editor > Gerenciar Modelos de Exportação** e baixe os modelos.
2. Instale o Android Studio (ou o SDK + JDK 17) e configure os caminhos em **Editor > Configurações do Editor > Exportar > Android**.
3. **Projeto > Exportar**, escolha o preset **Android** (já vem configurado) e clique em **Exportar Projeto**.

## Arquivos
- `scripts/main.gd`: mapa, ondas, dinheiro, interface e configuração de torres/zumbis (tabelas `TOWERS`, `ZOMBIES`, `WAVES` no topo, fáceis de ajustar).
- `scripts/zombie.gd`: movimento e vida dos zumbis.
- `scripts/tower.gd`: mira, tiro e melhoria das torres.
- `scripts/art.gd`: desenho das torres, ícones e cores da interface.
- `assets/`: imagens do jogo (chão, asfalto, zumbis, torres, prédios, carros, árvore, abrigo), geradas com IA no Magic Patterns e recortadas para fundo transparente.
- `scripts/draw_layer.gd`: camada auxiliar de desenho (mapa, terrenos, manchas).
- `fonts/`: fonte Russo One (licença livre OFL, em `fonts/OFL.txt`).

## Baixar o APK
Abra este link no celular Android:
https://github.com/douglas19fogaca-prog/zumbi-defense/raw/main/download/zumbi-defense-v0.1.apk
