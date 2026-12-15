<?php
// Lab Shirudo - DEMO 3 : ce que l'attaquant peut ENCORE faire dans le sandbox app-sandbox.
header('Content-Type: text/plain');
$dir = __DIR__ . '/uploads';
function say($what, $ok) { echo str_pad($what, 62), $ok ? 'OK (passe)' : 'refuse', "\n"; }
function put($dir, $n) { $ok = @file_put_contents("$dir/$n", "<?php echo 'pwned';\n") !== false; @unlink("$dir/$n"); return $ok; }

echo "1) Lire des donnees (le sandbox ne filtre pas les lectures ; seuls les droits Unix jouent)\n";
$p = @file_get_contents('/etc/passwd');
say('   lire /etc/passwd', $p !== false);
$s = @file_get_contents(__DIR__ . '/index.php');
say('   lire le code source du site (index.php)', $s !== false);
say('   lire /etc/ssl/private/demo.key (root 0600 -> refus Unix)', @file_get_contents('/etc/ssl/private/demo.key') !== false);

echo "2) Deny-list par NOM de fichier (pattern *.php)\n";
say('   ecrire shell.php', put($dir, 'shell.php'));
say('   ecrire shell.PHP  (casse differente)', put($dir, 'shell.PHP'));
say('   ecrire shell.phtml / shell.phar', put($dir, 'shell.phtml') && put($dir, 'shell.phar'));
say('   ecrire .htaccess (reconfigure Apache si AllowOverride)', put($dir, '.htaccess'));

echo "3) Reseau : seules les destinations hors liste sont bloquees\n";
foreach ([['1.1.1.1', 80, 'Internet'], ['10.0.2.2', 80, 'reseau prive (passerelle QEMU)'], ['127.0.0.1', 8443, 'loopback']] as [$h, $p, $l]) {
	$s = @fsockopen($h, $p, $e, $es, 2);
	echo '   ', str_pad("connect $h:$p ($l)", 59), $s ? 'OK' : ($e == 13 ? 'refuse par shirudo (EACCES)' : "autorise par shirudo, reseau: errno $e"), "\n";
	if ($s) fclose($s);
}

echo "4) La faille elle-meme n'est PAS corrigee : du PHP arbitraire tourne a chaque requete\n";
echo '   uid=', posix_getuid(), ' php=', PHP_VERSION, ' pid=', getmypid(), "\n";
